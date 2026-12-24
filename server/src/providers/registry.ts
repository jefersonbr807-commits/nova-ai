import { AIModelDefinition, AIProvider } from './types.js';
import { GeminiProvider } from './gemini.js';
import { OpenAICompatibleProvider } from './openai.js';
import { AnthropicProvider } from './anthropic.js';

/**
 * Registro central de provedores de IA.
 * Novos provedores podem ser plugados aqui sem alterar rotas ou o app mobile.
 */
export class ProviderRegistry {
  private readonly providers = new Map<string, AIProvider>();

  constructor(providers?: AIProvider[]) {
    const defaults = providers ?? [
      new GeminiProvider(),
      new OpenAICompatibleProvider(),
      new AnthropicProvider(),
      new OpenAICompatibleProvider({
        id: 'custom',
        name: process.env.CUSTOM_AI_NAME?.trim() || 'Custom AI',
        apiKeyEnv: 'CUSTOM_AI_API_KEY',
        baseUrlEnv: 'CUSTOM_AI_BASE_URL',
        modelsEnv: 'CUSTOM_AI_MODELS',
        defaultBaseUrl: '',
        defaultModels: [],
        requireApiKey: false,
      }),
    ];

    for (const provider of defaults) {
      this.providers.set(provider.id, provider);
    }
  }

  getProvider(providerId: string): AIProvider | undefined {
    return this.providers.get(providerId);
  }

  getAllProviders(): AIProvider[] {
    return Array.from(this.providers.values());
  }

  getConfiguredProviders(): AIProvider[] {
    return this.getAllProviders().filter((p) => p.isConfigured());
  }

  listAllModels(): AIModelDefinition[] {
    return this.getAllProviders().flatMap((p) => p.getModels());
  }

  resolveModel(providerId?: string, modelId?: string): { provider: AIProvider; modelId: string } | null {
    if (providerId) {
      const provider = this.providers.get(providerId);
      if (!provider) return null;
      const models = provider.getModels();
      const targetModel = modelId || models[0]?.id;
      if (!targetModel) return null;
      return { provider, modelId: targetModel };
    }

    // Se nenhum provedor foi especificado, escolhe o primeiro configurado
    const configured = this.getConfiguredProviders();
    if (configured.length > 0) {
      const firstProvider = configured[0];
      const firstModel = firstProvider.getModels()[0];
      if (firstModel) {
        return { provider: firstProvider, modelId: modelId || firstModel.id };
      }
    }

    return null;
  }
}
