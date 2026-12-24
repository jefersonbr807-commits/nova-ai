import {
  AIModelDefinition,
  AIProvider,
  decodeTextAttachment,
  isImageMime,
  ProviderError,
  StreamChatRequest,
} from './types.js';
import { readSseStream } from './sse.js';

const DEFAULT_OPENAI_MODELS = ['gpt-4o-mini', 'gpt-4o', 'o3-mini'];

const MODEL_META: Record<string, { displayName: string; description: string; vision: boolean }> = {
  'gpt-4o-mini': {
    displayName: 'GPT-4o mini',
    description: 'Rápido e econômico com suporte a visão',
    vision: true,
  },
  'gpt-4o': {
    displayName: 'GPT-4o',
    description: 'Modelo multimodal avançado da OpenAI',
    vision: true,
  },
  'o3-mini': {
    displayName: 'o3-mini',
    description: 'Raciocínio lógico, matemática e programação',
    vision: false,
  },
};

export interface OpenAIProviderOptions {
  id?: string;
  name?: string;
  apiKeyEnv?: string;
  baseUrlEnv?: string;
  modelsEnv?: string;
  defaultBaseUrl?: string;
  defaultModels?: string[];
  requireApiKey?: boolean;
}

export class OpenAICompatibleProvider implements AIProvider {
  readonly id: string;
  readonly name: string;
  private readonly apiKeyEnv: string;
  private readonly baseUrlEnv?: string;
  private readonly modelsEnv: string;
  private readonly defaultBaseUrl: string;
  private readonly defaultModels: string[];
  private readonly requireApiKey: boolean;

  constructor(options: OpenAIProviderOptions = {}) {
    this.id = options.id ?? 'openai';
    this.name = options.name ?? 'OpenAI';
    this.apiKeyEnv = options.apiKeyEnv ?? 'OPENAI_API_KEY';
    this.baseUrlEnv = options.baseUrlEnv;
    this.modelsEnv = options.modelsEnv ?? 'OPENAI_MODELS';
    this.defaultBaseUrl = options.defaultBaseUrl ?? 'https://api.openai.com/v1';
    this.defaultModels = options.defaultModels ?? DEFAULT_OPENAI_MODELS;
    this.requireApiKey = options.requireApiKey ?? true;
  }

  private getApiKey(): string {
    return (process.env[this.apiKeyEnv] ?? '').trim();
  }

  private getBaseUrl(): string {
    const raw = this.baseUrlEnv ? (process.env[this.baseUrlEnv] ?? '').trim() : '';
    const url = raw || this.defaultBaseUrl;
    return url.replace(/\/+$/, '');
  }

  isConfigured(): boolean {
    if (this.baseUrlEnv) {
      const hasUrl = (process.env[this.baseUrlEnv] ?? '').trim().length > 0;
      if (!hasUrl) return false;
      return this.requireApiKey ? this.getApiKey().length > 0 : true;
    }
    return this.getApiKey().length > 0;
  }

  getModels(): AIModelDefinition[] {
    const envModels = (process.env[this.modelsEnv] ?? '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    const ids = envModels.length > 0 ? envModels : this.defaultModels;
    const configured = this.isConfigured();

    return ids.map((id) => {
      const meta = MODEL_META[id];
      return {
        id,
        providerId: this.id,
        providerName: this.name,
        displayName: meta?.displayName ?? id,
        description: meta?.description ?? `Modelo via ${this.name}`,
        supportsVision: meta?.vision ?? true,
        configured,
      };
    });
  }

  async streamChat(
    request: StreamChatRequest,
    signal: AbortSignal,
    onDelta: (text: string) => void
  ): Promise<{ finishReason?: string }> {
    if (!this.isConfigured()) {
      const hint = this.baseUrlEnv
        ? `Configure ${this.baseUrlEnv} (e ${this.modelsEnv}) no servidor.`
        : `A chave ${this.apiKeyEnv} não está configurada no servidor.`;
      throw new ProviderError('PROVIDER_NOT_CONFIGURED', hint, 503);
    }

    const messages: Array<Record<string, unknown>> = [];

    if (request.systemPrompt?.trim()) {
      messages.push({ role: 'system', content: request.systemPrompt.trim() });
    }

    for (const msg of request.messages) {
      if (msg.role === 'system') continue;

      const hasImage = msg.attachments?.some((a) => isImageMime(a.mimeType)) ?? false;
      let text = msg.content;

      if (msg.attachments && msg.attachments.length > 0) {
        for (const att of msg.attachments) {
          if (!isImageMime(att.mimeType)) {
            const decoded = decodeTextAttachment(att);
            if (decoded) {
              text += decoded;
            } else {
              text += `\n\n[Arquivo anexado: ${att.name} (${att.mimeType})]`;
            }
          }
        }
      }

      if (hasImage && msg.role === 'user') {
        const contentParts: Array<Record<string, unknown>> = [
          { type: 'text', text: text || 'Analise a imagem anexada.' },
        ];
        for (const att of msg.attachments ?? []) {
          if (isImageMime(att.mimeType)) {
            const mime = att.mimeType === 'image/jpg' ? 'image/jpeg' : att.mimeType;
            contentParts.push({
              type: 'image_url',
              image_url: { url: `data:${mime};base64,${att.dataBase64}` },
            });
          }
        }
        messages.push({ role: msg.role, content: contentParts });
      } else {
        messages.push({ role: msg.role, content: text });
      }
    }

    const isReasoningModel = /^o[1-9]/i.test(request.modelId);
    const body: Record<string, unknown> = {
      model: request.modelId,
      messages,
      stream: true,
    };

    if (!isReasoningModel && request.temperature !== undefined) {
      body.temperature = request.temperature;
    }
    if (request.maxTokens) {
      body.max_tokens = request.maxTokens;
    }

    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
    };
    const apiKey = this.getApiKey();
    if (apiKey) {
      headers.Authorization = `Bearer ${apiKey}`;
    }

    const url = `${this.getBaseUrl()}/chat/completions`;
    const response = await fetch(url, {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
      signal,
    });

    if (!response.ok || !response.body) {
      const errText = await response.text().catch(() => '');
      let message = `Erro na API ${this.name} (HTTP ${response.status}).`;
      try {
        const parsed = JSON.parse(errText);
        if (parsed?.error?.message) {
          message = `${this.name}: ${parsed.error.message}`;
        }
      } catch {
        if (errText) message = `${this.name} (HTTP ${response.status}): ${errText.slice(0, 200)}`;
      }
      throw new ProviderError('UPSTREAM_ERROR', message, response.status);
    }

    let finishReason: string | undefined;

    await readSseStream(response.body, signal, (data) => {
      if (data === '[DONE]') return;
      try {
        const parsed = JSON.parse(data);
        const choice = parsed?.choices?.[0];
        const delta = choice?.delta?.content;
        if (typeof delta === 'string' && delta.length > 0) {
          onDelta(delta);
        }
        if (choice?.finish_reason) {
          finishReason = String(choice.finish_reason);
        }
      } catch {
        // Ignora fragmentos SSE inválidos
      }
    });

    return { finishReason };
  }
}
