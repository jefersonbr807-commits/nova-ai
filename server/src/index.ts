import 'dotenv/config';
import { createApp } from './app.js';
import { ProviderRegistry } from './providers/registry.js';

const port = Number.parseInt(process.env.PORT ?? '3000', 10);
const host = process.env.HOST ?? '0.0.0.0';

const registry = new ProviderRegistry();
const app = createApp({ registry });

app.listen(port, host, () => {
  const configured = registry.getConfiguredProviders();
  console.log(`\n🚀 NOVA AI Server rodando em http://${host}:${port}`);
  if (configured.length === 0) {
    console.log(
      '⚠️  Nenhum provedor de IA configurado ainda. Copie .env.example para .env e informe GEMINI_API_KEY, OPENAI_API_KEY, ANTHROPIC_API_KEY ou CUSTOM_AI_BASE_URL.'
    );
  } else {
    console.log(
      `✅ Provedores ativos: ${configured.map((p) => p.name).join(', ')}`
    );
  }
});
