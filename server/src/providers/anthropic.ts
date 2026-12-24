import {
  AIModelDefinition,
  AIProvider,
  decodeTextAttachment,
  isImageMime,
  ProviderError,
  StreamChatRequest,
} from './types.js';
import { readSseStream } from './sse.js';

const DEFAULT_ANTHROPIC_MODELS = [
  'claude-3-7-sonnet-latest',
  'claude-3-5-haiku-latest',
];

const MODEL_META: Record<string, { displayName: string; description: string }> = {
  'claude-3-7-sonnet-latest': {
    displayName: 'Claude 3.7 Sonnet',
    description: 'Excelente em escrita, análise e programação',
  },
  'claude-3-5-haiku-latest': {
    displayName: 'Claude 3.5 Haiku',
    description: 'Respostas muito rápidas e precisas',
  },
};

export class AnthropicProvider implements AIProvider {
  readonly id = 'anthropic';
  readonly name = 'Anthropic Claude';

  private getApiKey(): string {
    return (process.env.ANTHROPIC_API_KEY ?? '').trim();
  }

  isConfigured(): boolean {
    return this.getApiKey().length > 0;
  }

  getModels(): AIModelDefinition[] {
    const envModels = (process.env.ANTHROPIC_MODELS ?? '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    const ids = envModels.length > 0 ? envModels : DEFAULT_ANTHROPIC_MODELS;
    const configured = this.isConfigured();

    return ids.map((id) => {
      const meta = MODEL_META[id];
      return {
        id,
        providerId: this.id,
        providerName: this.name,
        displayName: meta?.displayName ?? id,
        description: meta?.description ?? 'Modelo Anthropic Claude',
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
        'A chave ANTHROPIC_API_KEY não está configurada no servidor.',
        503
      );
    }

    const messages = request.messages
      .filter((m) => m.role !== 'system')
      .map((msg) => {
        const blocks: Array<Record<string, unknown>> = [];
        let text = msg.content;

        if (msg.attachments && msg.attachments.length > 0) {
          for (const att of msg.attachments) {
            if (isImageMime(att.mimeType)) {
              blocks.push({
                type: 'image',
                source: {
                  type: 'base64',
                  media_type: att.mimeType === 'image/jpg' ? 'image/jpeg' : att.mimeType,
                  data: att.dataBase64,
                },
              });
            } else {
              const decoded = decodeTextAttachment(att);
              if (decoded) {
                text += decoded;
              } else {
                text += `\n\n[Arquivo anexado: ${att.name} (${att.mimeType})]`;
              }
            }
          }
        }

        if (text.trim().length > 0 || blocks.length === 0) {
          blocks.push({ type: 'text', text: text || ' ' });
        }

        return {
          role: msg.role === 'assistant' ? 'assistant' : 'user',
          content: blocks,
        };
      });

    const body: Record<string, unknown> = {
      model: request.modelId,
      max_tokens: request.maxTokens ?? 4096,
      stream: true,
      messages,
      ...(request.temperature !== undefined ? { temperature: request.temperature } : {}),
      ...(request.systemPrompt?.trim() ? { system: request.systemPrompt.trim() } : {}),
    };

    const response = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
      },
      body: JSON.stringify(body),
      signal,
    });

    if (!response.ok || !response.body) {
      const errText = await response.text().catch(() => '');
      let message = `Erro na API Anthropic (HTTP ${response.status}).`;
      try {
        const parsed = JSON.parse(errText);
        if (parsed?.error?.message) {
          message = `Claude: ${parsed.error.message}`;
        }
      } catch {
        if (errText) message = `Claude (HTTP ${response.status}): ${errText.slice(0, 200)}`;
      }
      throw new ProviderError('UPSTREAM_ERROR', message, response.status);
    }

    let finishReason: string | undefined;

    await readSseStream(response.body, signal, (data, eventName) => {
      try {
        const parsed = JSON.parse(data);
        if (
          eventName === 'content_block_delta' ||
          parsed?.type === 'content_block_delta'
        ) {
          const text = parsed?.delta?.text;
          if (typeof text === 'string' && text.length > 0) {
            onDelta(text);
          }
        } else if (
          eventName === 'message_delta' ||
          parsed?.type === 'message_delta'
        ) {
          if (parsed?.delta?.stop_reason) {
            finishReason = String(parsed.delta.stop_reason);
          }
        } else if (eventName === 'error' || parsed?.type === 'error') {
          throw new ProviderError(
            'UPSTREAM_ERROR',
            parsed?.error?.message ?? 'Erro durante o streaming da Anthropic.'
          );
        }
      } catch (err) {
        if (err instanceof ProviderError) throw err;
      }
    });

    return { finishReason };
  }
}
