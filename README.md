# NOVA AI — Aplicativo de Chatbot com IA Real (Android + Backend Seguro)

Aplicativo Android completo desenvolvido em **Flutter (Material 3)** conectado a um backend proxy seguro em **Node.js + TypeScript + Express** com arquitetura multi-provedor e streaming em tempo real via Server-Sent Events (SSE).

---

## Arquitetura do Projeto

```text
nova_ai/
├── server/                     # Backend seguro (chaves de API ficam SOMENTE aqui)
│   ├── src/
│   │   ├── app.ts              # Rotas /api/health, /api/models, /api/chat/stream
│   │   ├── index.ts            # Inicialização do servidor HTTP
│   │   └── providers/
│   │       ├── types.ts        # Contrato comum AIProvider + utilitários de anexos
│   │       ├── sse.ts          # Parser incremental de Server-Sent Events
│   │       ├── gemini.ts       # Google Gemini (streaming + visão)
│   │       ├── openai.ts       # OpenAI e compatíveis (Groq, DeepSeek, OpenRouter, Ollama...)
│   │       ├── anthropic.ts    # Anthropic Claude (streaming + visão)
│   │       └── registry.ts     # Registro dinâmico de provedores e modelos
│   ├── test/
│   │   └── server.test.ts      # Testes automatizados do servidor
│   └── .env.example            # Modelo de configuração de chaves reais
│
└── app/                        # Aplicativo Android (Flutter 3.50 / Material 3)
    ├── lib/
    │   ├── core/theme/         # Identidade visual NOVA AI (tema escuro e claro)
    │   ├── models/             # Modelos de conversa, mensagem, anexo, IA e settings
    │   ├── services/           # StorageService (persistência) + AiApiService (SSE)
    │   ├── state/              # ChatController (ChangeNotifier)
    │   ├── widgets/            # NovaLogo, WelcomeView, MessageBubble, ComposerBar, NovaDrawer
    │   └── screens/            # ChatScreen e SettingsScreen
    ├── android/                # Ícone adaptativo NOVA AI, permissões e config APK
    └── test/
        └── widget_test.dart    # Testes unitários e de widgets
```

### Princípios de Segurança
- **Nenhuma chave de API no APK:** `GEMINI_API_KEY`, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY` e `CUSTOM_AI_API_KEY` ficam apenas no servidor.
- **Nenhuma resposta simulada:** se nenhuma chave real estiver configurada, o servidor retorna HTTP `503` com uma mensagem clara.
- **Troca de modelos sem rebuild:** o aplicativo consulta `GET /api/models` dinamicamente.
- **Cancelamento real:** clicar em **Interromper** fecha o stream HTTP e o servidor aborta imediatamente a chamada ao provedor via `AbortController`.

---

## Como Configurar e Executar o Backend

1. Entre na pasta `server` e crie o arquivo `.env`:
   ```bash
   cd server
   cp .env.example .env
   ```
2. Preencha **pelo menos uma** chave real de API no `.env`:
   - `GEMINI_API_KEY` (Google Gemini)
   - `OPENAI_API_KEY` (OpenAI)
   - `ANTHROPIC_API_KEY` (Anthropic Claude)
   - Ou um servidor compatível com OpenAI via `CUSTOM_AI_BASE_URL`, `CUSTOM_AI_API_KEY` e `CUSTOM_AI_MODELS` (Groq, DeepSeek, OpenRouter, Ollama, LM Studio).
3. Instale as dependências e inicie o servidor:
   ```bash
   npm install
   npm run build
   npm start
   ```
4. Execute os testes automatizados:
   ```bash
   npm test
   ```

---

## Como Testar e Gerar o APK Android

```bash
cd app
flutter pub get
flutter test
flutter build apk --release
```

O APK instalável é gerado em:
`app/build/app/outputs/flutter-apk/app-release.apk`

### Conectando o App ao Backend
- **Emulador Android:** já vem configurado como `http://10.0.2.2:3000`.
- **Celular físico na mesma rede Wi-Fi:** abra **Configurações** no app e informe `http://SEU_IP_LOCAL:3000` (ex.: `http://192.168.0.15:3000`).
- **Produção:** publique o backend em um host com HTTPS (Cloud Run, Railway, Render, VPS, etc.) e defina `SERVER_AUTH_TOKEN` para proteção adicional.
