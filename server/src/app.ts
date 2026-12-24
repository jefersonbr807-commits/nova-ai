import express, { NextFunction, Request, Response } from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import { z } from 'zod';
import { ProviderRegistry } from './providers/registry.js';
import { ProviderError, StreamEvent } from './providers/types.js';

const DEFAULT_SYSTEM_PROMPT =
  'Você é o NOVA AI, um assistente de inteligência artificial moderno, prestativo, preciso e claro. ' +
  'Responda no mesmo idioma do usuário (português por padrão), organize explicações complexas com tópicos, ' +
  'escreva código limpo e bem formatado em Markdown, e resolva problemas matemáticos passo a passo.';

const attachmentSchema = z.object({
  id: z.string().optional(),
  name: z.string().min(1).max(255),
  mimeType: z.string().min(1).max(120),
  dataBase64: z.string().max(12_000_000), // ~9MB de arquivo binário
  sizeBytes: z.number().int().nonnegative().optional(),
});

const messageSchema = z.object({
  role: z.enum(['user', 'assistant', 'system']),
  content: z.string().max(100_000),
  attachments: z.array(attachmentSchema).max(6).optional(),
});

const chatRequestSchema = z.object({
  providerId: z.string().min(1).max(64).optional(),
  modelId: z.string().min(1).max(120).optional(),
  messages: z.array(messageSchema).min(1).max(100),
  systemPrompt: z.string().max(10_000).optional(),
  temperature: z.number().min(0).max(2).optional(),
  maxTokens: z.number().int().min(1).max(32_768).optional(),
});

function writeSse(res: Response, event: StreamEvent): void {
  res.write(`data: ${JSON.stringify(event)}\n\n`);
}

export interface CreateAppOptions {
  registry?: ProviderRegistry;
  enableRateLimit?: boolean;
}

export function createApp(options: CreateAppOptions = {}): express.Express {
  const registry = options.registry ?? new ProviderRegistry();
  const app = express();

  app.disable('x-powered-by');
  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: 'cross-origin' },
    })
  );

  const corsOrigin = (process.env.CORS_ORIGIN ?? '*').trim();
  app.use(
    cors({
      origin:
        corsOrigin === '*'
          ? true
          : corsOrigin.split(',').map((o) => o.trim()),
      methods: ['GET', 'POST', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization'],
    })
  );

  app.use(express.json({ limit: '16mb' }));

  if (options.enableRateLimit !== false) {
    app.use(
      '/api/',
      rateLimit({
        windowMs: 60_000,
        limit: 60,
        standardHeaders: true,
        legacyHeaders: false,
        message: {
          error: {
            code: 'RATE_LIMITED',
            message: 'Muitas requisições em pouco tempo. Aguarde alguns segundos e tente novamente.',
          },
        },
      })
    );
  }

  // Middleware de autenticação opcional por token de servidor
  const requireServerToken = (req: Request, res: Response, next: NextFunction) => {
    const configuredToken = (process.env.SERVER_AUTH_TOKEN ?? '').trim();
    if (!configuredToken) {
      next();
      return;
    }

    const authHeader = req.headers.authorization ?? '';
    const token = authHeader.startsWith('Bearer ')
      ? authHeader.slice(7).trim()
      : '';

    if (token !== configuredToken) {
      res.status(401).json({
        error: {
          code: 'UNAUTHORIZED',
          message: 'Token de acesso ao servidor inválido ou ausente.',
        },
      });
      return;
    }
    next();
  };

  // Health check (público para facilitar diagnóstico de conexão)
  app.get('/api/health', (_req: Request, res: Response) => {
    const configuredProviders = registry.getConfiguredProviders();
    res.json({
      status: 'ok',
      service: 'NOVA AI Server',
      version: '1.0.0',
      timestamp: new Date().toISOString(),
      configuredProviders: configuredProviders.map((p) => ({
        id: p.id,
        name: p.name,
      })),
      hasAnyProvider: configuredProviders.length > 0,
      authRequired: (process.env.SERVER_AUTH_TOKEN ?? '').trim().length > 0,
    });
  });

  // Lista dinâmica de modelos disponíveis (permite trocar de modelo sem rebuild do app)
  app.get('/api/models', requireServerToken, (_req: Request, res: Response) => {
    const models = registry.listAllModels();
    const configuredCount = models.filter((m) => m.configured).length;
    res.json({
      models,
      configuredCount,
      defaultModel: models.find((m) => m.configured) ?? null,
    });
  });

  // Endpoint principal de chat com streaming SSE e cancelamento real
  app.post('/api/chat/stream', requireServerToken, async (req: Request, res: Response) => {
    const parsed = chatRequestSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({
        error: {
          code: 'INVALID_REQUEST',
          message: 'Dados da requisição inválidos.',
          details: parsed.error.flatten().fieldErrors,
        },
      });
      return;
    }

    const body = parsed.data;
    const resolved = registry.resolveModel(body.providerId, body.modelId);

    if (!resolved) {
      res.status(503).json({
        error: {
          code: 'NO_PROVIDER_CONFIGURED',
          message:
            'Nenhum provedor de IA real está configurado no servidor. ' +
            'Defina GEMINI_API_KEY, OPENAI_API_KEY, ANTHROPIC_API_KEY ou CUSTOM_AI_BASE_URL no arquivo .env do servidor.',
        },
      });
      return;
    }

    if (!resolved.provider.isConfigured()) {
      res.status(503).json({
        error: {
          code: 'PROVIDER_NOT_CONFIGURED',
          message:
            `O provedor "${resolved.provider.name}" não possui chave de API configurada no servidor. ` +
            'Configure a variável de ambiente correspondente no servidor ou selecione outro modelo.',
        },
      });
      return;
    }

    // Configura headers de streaming Server-Sent Events
    res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
    res.setHeader('Cache-Control', 'no-cache, no-transform');
    res.setHeader('Connection', 'keep-alive');
    res.setHeader('X-Accel-Buffering', 'no');
    res.flushHeaders();

    const abortController = new AbortController();
    const onClose = () => {
      if (!res.writableEnded) {
        abortController.abort();
      }
    };
    res.on('close', onClose);

    const systemPrompt =
      body.systemPrompt?.trim() ||
      process.env.DEFAULT_SYSTEM_PROMPT?.trim() ||
      DEFAULT_SYSTEM_PROMPT;

    try {
      writeSse(res, {
        type: 'meta',
        providerId: resolved.provider.id,
        modelId: resolved.modelId,
      });

      const result = await resolved.provider.streamChat(
        {
          providerId: resolved.provider.id,
          modelId: resolved.modelId,
          messages: body.messages,
          systemPrompt,
          temperature: body.temperature,
          maxTokens: body.maxTokens,
        },
        abortController.signal,
        (deltaText) => {
          if (!abortController.signal.aborted && !res.writableEnded) {
            writeSse(res, { type: 'delta', text: deltaText });
          }
        }
      );

      if (!abortController.signal.aborted && !res.writableEnded) {
        writeSse(res, { type: 'done', finishReason: result.finishReason });
      }
    } catch (error) {
      if (abortController.signal.aborted) {
        return;
      }

      if (error instanceof ProviderError) {
        writeSse(res, {
          type: 'error',
          code: error.code,
          message: error.message,
        });
      } else {
        const msg =
          error instanceof Error
            ? error.message
            : 'Erro inesperado ao se comunicar com o provedor de IA.';
        writeSse(res, {
          type: 'error',
          code: 'INTERNAL_ERROR',
          message: msg,
        });
      }
    } finally {
      res.off('close', onClose);
      if (!res.writableEnded) {
        res.end();
      }
    }
  });

  // Fallback 404
  app.use((_req: Request, res: Response) => {
    res.status(404).json({
      error: {
        code: 'NOT_FOUND',
        message: 'Endpoint não encontrado.',
      },
    });
  });

  // Error handler global
  app.use((err: Error, _req: Request, res: Response, _next: NextFunction) => {
    console.error('[NOVA AI Server Error]', err.message);
    res.status(500).json({
      error: {
        code: 'SERVER_ERROR',
        message: 'Erro interno do servidor.',
      },
    });
  });

  return app;
}
