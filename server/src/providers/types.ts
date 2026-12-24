export type Role = 'user' | 'assistant' | 'system';

export interface AttachmentInput {
  id?: string;
  name: string;
  mimeType: string;
  /** Base64-encoded payload (images or UTF-8 text files) */
  dataBase64: string;
  sizeBytes?: number;
}

export interface ChatMessageInput {
  role: Role;
  content: string;
  attachments?: AttachmentInput[];
}

export interface AIModelDefinition {
  id: string;
  providerId: string;
  providerName: string;
  displayName: string;
  description: string;
  supportsVision: boolean;
  configured: boolean;
}

export interface StreamChatRequest {
  providerId: string;
  modelId: string;
  messages: ChatMessageInput[];
  systemPrompt?: string;
  temperature?: number;
  maxTokens?: number;
}

export type StreamEvent =
  | { type: 'meta'; providerId: string; modelId: string }
  | { type: 'delta'; text: string }
  | { type: 'done'; finishReason?: string }
  | { type: 'error'; code: string; message: string };

/**
 * Contrato comum para qualquer provedor de LLM conectado ao NOVA AI.
 * Permite adicionar ou trocar provedores e modelos sem alterar o aplicativo Android.
 */
export interface AIProvider {
  readonly id: string;
  readonly name: string;
  isConfigured(): boolean;
  getModels(): AIModelDefinition[];
  streamChat(
    request: StreamChatRequest,
    signal: AbortSignal,
    onDelta: (text: string) => void
  ): Promise<{ finishReason?: string }>;
}

/**
 * Erro padronizado de provedor para mensagens claras ao usuário.
 */
export class ProviderError extends Error {
  constructor(
    public readonly code: string,
    message: string,
    public readonly statusCode: number = 502
  ) {
    super(message);
    this.name = 'ProviderError';
  }
}

/**
 * Utilitário para ler arquivos de texto enviados em base64 e anexá-los com segurança ao prompt.
 */
export function decodeTextAttachment(att: AttachmentInput): string | null {
  const mime = att.mimeType.toLowerCase();
  const isText =
    mime.startsWith('text/') ||
    mime === 'application/json' ||
    mime === 'application/xml' ||
    mime === 'application/javascript' ||
    mime === 'application/x-yaml' ||
    /\.(txt|md|csv|json|xml|yaml|yml|dart|py|js|ts|tsx|jsx|java|kt|c|cpp|h|rs|go|sql|html|css|sh)$/i.test(
      att.name
    );
  if (!isText) return null;

  try {
    const raw = Buffer.from(att.dataBase64, 'base64').toString('utf8');
    // Limita tamanho de texto injetado para evitar estouro de contexto
    const maxChars = 60_000;
    const content =
      raw.length > maxChars
        ? raw.slice(0, maxChars) + '\n\n[...conteúdo truncado por limite de tamanho...]'
        : raw;
    return `\n\n--- Arquivo anexado: ${att.name} (${att.mimeType}) ---\n${content}\n--- Fim do arquivo ---`;
  } catch {
    return null;
  }
}

export function isImageMime(mimeType: string): boolean {
  return /^image\/(png|jpeg|jpg|webp|gif)$/i.test(mimeType);
}
