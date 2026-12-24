import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/chat_models.dart';

class ServerHealth {
  final bool ok;
  final bool hasAnyProvider;
  final bool authRequired;
  final List<String> configuredProviders;
  final String message;

  const ServerHealth({
    required this.ok,
    required this.hasAnyProvider,
    required this.authRequired,
    required this.configuredProviders,
    required this.message,
  });
}

class AiApiException implements Exception {
  final String code;
  final String message;
  final int? statusCode;

  const AiApiException(this.message, {this.code = 'ERROR', this.statusCode});

  @override
  String toString() => message;
}

class StreamChunkEvent {
  final String type; // meta | delta | done | error
  final String? text;
  final String? providerId;
  final String? modelId;
  final String? errorMessage;

  const StreamChunkEvent({
    required this.type,
    this.text,
    this.providerId,
    this.modelId,
    this.errorMessage,
  });
}

/// Cliente HTTP/SSE para comunicação segura com o backend NOVA AI.
/// Nenhuma chave de API fica armazenada no aplicativo Android.
class AiApiService {
  http.Client? _activeStreamClient;

  String _normalizeUrl(String serverUrl) {
    final trimmed = serverUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  Map<String, String> _headers(String authToken) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'text/event-stream, application/json',
    };
    final token = authToken.trim();
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<ServerHealth> checkHealth(String serverUrl) async {
    final uri = Uri.tryParse('${_normalizeUrl(serverUrl)}/api/health');
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return const ServerHealth(
        ok: false,
        hasAnyProvider: false,
        authRequired: false,
        configuredProviders: [],
        message: 'URL do servidor inválida. Exemplo: http://10.0.2.2:3000',
      );
    }

    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        return ServerHealth(
          ok: false,
          hasAnyProvider: false,
          authRequired: false,
          configuredProviders: const [],
          message: 'Servidor respondeu com HTTP ${response.statusCode}.',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final providers = (data['configuredProviders'] as List<dynamic>? ?? [])
          .map((e) => (e as Map<String, dynamic>)['name']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      final hasAny = data['hasAnyProvider'] as bool? ?? providers.isNotEmpty;

      return ServerHealth(
        ok: true,
        hasAnyProvider: hasAny,
        authRequired: data['authRequired'] as bool? ?? false,
        configuredProviders: providers,
        message: hasAny
            ? 'Conectado! Provedores ativos: ${providers.join(', ')}.'
            : 'Servidor online, mas nenhum provedor de IA possui chave configurada no .env.',
      );
    } on TimeoutException {
      return const ServerHealth(
        ok: false,
        hasAnyProvider: false,
        authRequired: false,
        configuredProviders: [],
        message: 'Tempo esgotado ao conectar ao servidor NOVA AI.',
      );
    } on SocketException {
      return const ServerHealth(
        ok: false,
        hasAnyProvider: false,
        authRequired: false,
        configuredProviders: [],
        message:
            'Não foi possível conectar ao servidor. Verifique a URL e se o backend está em execução.',
      );
    } catch (e) {
      return ServerHealth(
        ok: false,
        hasAnyProvider: false,
        authRequired: false,
        configuredProviders: const [],
        message: 'Erro ao testar conexão: $e',
      );
    }
  }

  Future<List<AiModelInfo>> fetchModels({
    required String serverUrl,
    String authToken = '',
  }) async {
    final uri = Uri.tryParse('${_normalizeUrl(serverUrl)}/api/models');
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const AiApiException('URL do servidor inválida.');
    }

    try {
      final response = await http
          .get(uri, headers: _headers(authToken))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 401) {
        throw const AiApiException(
          'Token de acesso do servidor inválido ou ausente.',
          code: 'UNAUTHORIZED',
          statusCode: 401,
        );
      }
      if (response.statusCode != 200) {
        throw AiApiException(
          'Não foi possível carregar os modelos (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final list = (data['models'] as List<dynamic>? ?? [])
          .map((e) => AiModelInfo.fromJson(e as Map<String, dynamic>))
          .toList();
      return list;
    } on AiApiException {
      rethrow;
    } on TimeoutException {
      throw const AiApiException('Tempo esgotado ao buscar modelos no servidor.');
    } on SocketException {
      throw const AiApiException(
        'Servidor inacessível. Verifique a URL em Configurações.',
      );
    } catch (e) {
      throw AiApiException('Erro ao carregar modelos: $e');
    }
  }

  /// Interrompe imediatamente a geração em andamento fechando a conexão HTTP.
  void cancelActiveStream() {
    _activeStreamClient?.close();
    _activeStreamClient = null;
  }

  /// Envia o histórico de conversa e retorna um stream de eventos SSE em tempo real.
  Stream<StreamChunkEvent> streamChat({
    required AppSettings settings,
    required List<ChatMessage> messages,
    String? providerId,
    String? modelId,
  }) async* {
    cancelActiveStream();
    final client = http.Client();
    _activeStreamClient = client;

    final uri = Uri.tryParse('${_normalizeUrl(settings.serverUrl)}/api/chat/stream');
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      _activeStreamClient = null;
      client.close();
      throw const AiApiException(
        'URL do servidor inválida. Ajuste em Configurações.',
      );
    }

    final payload = <String, dynamic>{
      if (providerId != null && providerId.isNotEmpty) 'providerId': providerId,
      if (modelId != null && modelId.isNotEmpty) 'modelId': modelId,
      'temperature': settings.temperature,
      if (settings.systemPrompt.trim().isNotEmpty)
        'systemPrompt': settings.systemPrompt.trim(),
      'messages': messages
          .where((m) => !m.isError)
          .map(
            (m) => {
              'role': m.role.name,
              'content': m.content,
              if (m.attachments.isNotEmpty)
                'attachments': m.attachments
                    .map((a) => a.toJson(includeData: true))
                    .toList(),
            },
          )
          .toList(),
    };

    try {
      final request = http.Request('POST', uri)
        ..headers.addAll(_headers(settings.serverAuthToken))
        ..body = jsonEncode(payload);

      final streamedResponse = await client
          .send(request)
          .timeout(const Duration(seconds: 30));

      if (streamedResponse.statusCode != 200) {
        final errBody = await streamedResponse.stream.bytesToString();
        String message = 'Erro do servidor (HTTP ${streamedResponse.statusCode}).';
        String code = 'HTTP_${streamedResponse.statusCode}';
        try {
          final parsed = jsonDecode(errBody) as Map<String, dynamic>;
          final err = parsed['error'] as Map<String, dynamic>?;
          if (err != null) {
            message = err['message']?.toString() ?? message;
            code = err['code']?.toString() ?? code;
          }
        } catch (_) {}
        throw AiApiException(
          message,
          code: code,
          statusCode: streamedResponse.statusCode,
        );
      }

      String buffer = '';
      await for (final chunk in streamedResponse.stream.transform(utf8.decoder)) {
        buffer += chunk;
        final parts = buffer.split('\n\n');
        buffer = parts.removeLast();

        for (final part in parts) {
          final event = parseSseBlock(part);
          if (event != null) {
            yield event;
          }
        }
      }

      if (buffer.trim().isNotEmpty) {
        final event = parseSseBlock(buffer);
        if (event != null) {
          yield event;
        }
      }
    } on AiApiException {
      rethrow;
    } on SocketException {
      throw const AiApiException(
        'Não foi possível conectar ao servidor NOVA AI. Verifique se o backend está online e a URL em Configurações.',
      );
    } on TimeoutException {
      throw const AiApiException(
        'A resposta demorou demais para iniciar. Tente novamente.',
      );
    } finally {
      if (identical(_activeStreamClient, client)) {
        _activeStreamClient = null;
      }
      client.close();
    }
  }

  /// Parseia um bloco SSE individual. Exposto para testes unitários.
  static StreamChunkEvent? parseSseBlock(String block) {
    final lines = block.split(RegExp(r'\r?\n'));
    final dataLines = <String>[];
    for (final line in lines) {
      if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
    if (dataLines.isEmpty) return null;

    try {
      final json = jsonDecode(dataLines.join('\n')) as Map<String, dynamic>;
      final type = json['type']?.toString() ?? '';
      return StreamChunkEvent(
        type: type,
        text: json['text']?.toString(),
        providerId: json['providerId']?.toString(),
        modelId: json['modelId']?.toString(),
        errorMessage: json['message']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }
}
