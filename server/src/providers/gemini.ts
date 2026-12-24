import {
  AIModelDefinition,
  AIProvider,
  decodeTextAttachment,
  isImageMime,
  ProviderError,
  StreamChatRequest,
} from './types.js';
import { readSseStream } from './sse.js';

const DEFAULT_GEMINI_MODELS = [
  'gemini-2.5-flash',
  'gemini-2.5-pro',
  'gemini-2.0-flash',
];

const MODEL_META: Record<string, { displayName: string; description: string }> = {
  'gemini-2.5-flash': {
    displayName: 'Gemini 2.5 Flash',
    description: 'Rápido, versátil e ideal para o dia a dia',
  },
  'gemini-2.5-pro': {
    displayName: 'Gemini 2.5 Pro',
    description: 'Raciocínio avançado, código e matemática complexa',
  },
  'gemini-2.0-flash': {
    displayName: 'Gemini 2.0 Flash',
    description: 'Baixa latência e respostas multimodais',
  },
};

export class GeminiProvider implements AIProvider {
  readonly id = 'gemini';
  readonly name = 'Google Gemini';

  private getApiKey(): string {
    return (process.env.GEMINI_API_KEY ?? '').trim();
  }

  isConfigured(): boolean {
    return this.getApiKey().length > 0;
  }

  getModels(): AIModelDefinition[] {
    const envModels = (process.env.GEMINI_MODELS ?? '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    const ids = envModels.length > 0 ? envModels : DEFAULT_GEMINI_MODELS;
    const configured = this.isConfigured();

    return ids.map((id) => {
      const meta = MODEL_META[id];
      return {
        id,
        providerId: this.id,
        providerName: this.name,
        displayName: meta?.displayName ?? id,
        description: meta?.description ?? 'Modelo Google Gemini',
        supportsVision: true,
        configured,
      };
    });
  }

  async streamChat(
    request: StreamChatRequest,
    signal: AbortSignal,
    onDelta: (text: string) => void
  ): Promise<{ finishReason?: string }> {
    const apiKey = this.getApiKey();
    if (!apiKey) {
      throw new ProviderError(
        'PROVIDER_NOT_CONFIGURED',
        'A chave GEMINI_API_KEY não está configurada no servidor.',
        503
      );
    }

    const contents = request.messages
      .filter((m) => m.role !== 'system')
      .map((msg) => {
        const parts: Array<Record<string, unknown>> = [];
        let text = msg.content;

        if (msg.attachments && msg.attachments.length > 0) {
          for (const att of msg.attachments) {
            if (isImageMime(att.mimeType)) {
              parts.push({
                inlineData: {
                  mimeType: att.mimeType === 'image/jpg' ? 'image/jpeg' : att.mimeType,
                  data: att.dataBase64,
                },
              });
            } else {
              const decoded = decodeTextAttachment(att);
              if (decoded) {
                text += decoded;
              } else {
                text += `\n\n[Arquivo anexado: ${att.name} (${att.mimeType}) — formato binário não suportado diretamente como texto]`;
              }
            }
          }
        }

        if (text.trim().length > 0 || parts.length === 0) {
          parts.unshift({ text: text || ' ' });
        }

        return {
          role: msg.role === 'assistant' ? 'model' : 'user',
          parts,
        };
      });

    const payload: Record<string, unknown> = {
      contents,
      generationConfig: {
        temperature: request.temperature ?? 0.7,
        ...(request.maxTokens ? { maxOutputTokens: request.maxTokens } : {}),
      },
    };

    if (request.systemPrompt?.trim()) {
      payload.systemInstruction = {
        parts: [{ text: request.systemPrompt.trim() }],
      };
    }

    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
      request.modelId
    )}:streamGenerateContent?alt=sse&key=${encodeURIComponent(apiKey)}`;

    const response = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
      signal,
    });

    if (!response.ok || !response.body) {
      const errText = await response.text().catch(() => '');
      let message = `Erro na API Gemini (HTTP ${response.status}).`;
      try {
        const parsed = JSON.parse(errText);
        if (parsed?.error?.message) {
          message = `Gemini: ${parsed.error.message}`;
        }
      } catch {
        if (errText) message = `Gemini (HTTP ${response.status}): ${errText.slice(0, 200)}`;
      }
      throw new ProviderError('UPSTREAM_ERROR', message, response.status);
    }

    let finishReason: string | undefined;

    await readSseStream(response.body, signal, (data) => {
      if (data === '[DONE]') return;
      try {
        const parsed = JSON.parse(data);
        const candidate = parsed?.candidates?.[0];
        const parts = candidate?.content?.parts;
        if (Array.isArray(parts)) {
          for (const part of parts) {
            if (typeof part?.text === 'string' && part.text.length > 0) {
              onDelta(part.text);
            }
          }
        }
        if (candidate?.finishReason) {
          finishReason = String(candidate.finishReason);
        }
      } catch {
        // Ignora fragmentos SSE malformados
      }
    });

    return { finishReason };
  }
}
