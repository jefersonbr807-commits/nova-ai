import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app.js';
import { ProviderRegistry } from '../src/providers/registry.js';
import { AIModelDefinition, AIProvider, StreamChatRequest } from '../src/providers/types.js';

class StubStreamProvider implements AIProvider {
  readonly id = 'stub';
  readonly name = 'Stub Test Provider';
  public lastRequest: StreamChatRequest | null = null;
  public aborted = false;

  constructor(private readonly configured: boolean) {}

  isConfigured(): boolean {
    return this.configured;
  }

  getModels(): AIModelDefinition[] {
    return [
      {
        id: 'stub-model-1',
        providerId: this.id,
        providerName: this.name,
        displayName: 'Stub Model 1',
        description: 'Modelo de teste unitário',
        supportsVision: true,
        configured: this.configured,
      },
    ];
  }

  async streamChat(
    request: StreamChatRequest,
    signal: AbortSignal,
    onDelta: (text: string) => void
  ): Promise<{ finishReason?: string }> {
    this.lastRequest = request;
    signal.addEventListener('abort', () => {
      this.aborted = true;
    });

    onDelta('Olá, ');
    onDelta('NOVA AI!');
    return { finishReason: 'stop' };
  }
}

async function startServer(registry: ProviderRegistry) {
  const app = createApp({ registry, enableRateLimit: false });
  const server = http.createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  assert.ok(address && typeof address === 'object');
  const baseUrl = `http://127.0.0.1:${address.port}`;
  return { server, baseUrl };
}

test('GET /api/health returns service status and configured providers', async () => {
  const registry = new ProviderRegistry([new StubStreamProvider(true)]);
  const { server, baseUrl } = await startServer(registry);
  try {
    const res = await fetch(`${baseUrl}/api/health`);
    assert.equal(res.status, 200);
    const data = (await res.json()) as {
      status: string;
      hasAnyProvider: boolean;
      configuredProviders: Array<{ id: string }>;
    };
    assert.equal(data.status, 'ok');
    assert.equal(data.hasAnyProvider, true);
    assert.equal(data.configuredProviders[0].id, 'stub');
  } finally {
    server.close();
  }
});

test('GET /api/models lists models dynamically from registry', async () => {
  const registry = new ProviderRegistry([new StubStreamProvider(true)]);
  const { server, baseUrl } = await startServer(registry);
  try {
    const res = await fetch(`${baseUrl}/api/models`);
    assert.equal(res.status, 200);
    const data = (await res.json()) as {
      models: AIModelDefinition[];
      configuredCount: number;
    };
    assert.equal(data.models.length, 1);
    assert.equal(data.configuredCount, 1);
    assert.equal(data.models[0].id, 'stub-model-1');
  } finally {
    server.close();
  }
});

test('POST /api/chat/stream returns 503 when no provider is configured (no fake responses)', async () => {
  const registry = new ProviderRegistry([new StubStreamProvider(false)]);
  const { server, baseUrl } = await startServer(registry);
  try {
    const res = await fetch(`${baseUrl}/api/chat/stream`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        messages: [{ role: 'user', content: 'Oi' }],
      }),
    });
    assert.equal(res.status, 503);
    const data = (await res.json()) as { error: { code: string } };
    assert.equal(data.error.code, 'NO_PROVIDER_CONFIGURED');
  } finally {
    server.close();
  }
});

test('POST /api/chat/stream validates request body', async () => {
  const registry = new ProviderRegistry([new StubStreamProvider(true)]);
  const { server, baseUrl } = await startServer(registry);
  try {
    const res = await fetch(`${baseUrl}/api/chat/stream`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ messages: [] }),
    });
    assert.equal(res.status, 400);
    const data = (await res.json()) as { error: { code: string } };
    assert.equal(data.error.code, 'INVALID_REQUEST');
  } finally {
    server.close();
  }
});

test('POST /api/chat/stream streams SSE meta, deltas, and done events', async () => {
  const provider = new StubStreamProvider(true);
  const registry = new ProviderRegistry([provider]);
  const { server, baseUrl } = await startServer(registry);
  try {
    const res = await fetch(`${baseUrl}/api/chat/stream`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        providerId: 'stub',
        modelId: 'stub-model-1',
        messages: [{ role: 'user', content: 'Diga olá' }],
        temperature: 0.4,
      }),
    });
    assert.equal(res.status, 200);
    assert.match(res.headers.get('content-type') ?? '', /text\/event-stream/);
    const body = await res.text();
    const events = body
      .split('\n\n')
      .filter((chunk) => chunk.startsWith('data: '))
      .map((chunk) => JSON.parse(chunk.slice(6)));

    assert.equal(events[0].type, 'meta');
    assert.equal(events[1].type, 'delta');
    assert.equal(events[1].text, 'Olá, ');
    assert.equal(events[2].type, 'delta');
    assert.equal(events[2].text, 'NOVA AI!');
    assert.equal(events[3].type, 'done');
    assert.equal(provider.lastRequest?.temperature, 0.4);
  } finally {
    server.close();
  }
});

test('SERVER_AUTH_TOKEN protects /api/models when configured', async () => {
  process.env.SERVER_AUTH_TOKEN = 'secret-test-token';
  const registry = new ProviderRegistry([new StubStreamProvider(true)]);
  const { server, baseUrl } = await startServer(registry);
  try {
    const unauthorized = await fetch(`${baseUrl}/api/models`);
    assert.equal(unauthorized.status, 401);

    const authorized = await fetch(`${baseUrl}/api/models`, {
      headers: { Authorization: 'Bearer secret-test-token' },
    });
    assert.equal(authorized.status, 200);
  } finally {
    delete process.env.SERVER_AUTH_TOKEN;
    server.close();
  }
});
