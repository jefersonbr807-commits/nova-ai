import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/chat_models.dart';
import '../services/ai_api_service.dart';
import '../services/storage_service.dart';

/// Gerencia todo o estado do aplicativo NOVA AI:
/// conversas persistentes, streaming em tempo real, cancelamento,
/// regeneração, troca dinâmica de modelos, anexos e configurações.
class ChatController extends ChangeNotifier {
  final StorageService _storage;
  final AiApiService _api;
  final _uuid = const Uuid();

  AppSettings _settings = const AppSettings();
  List<Conversation> _conversations = [];
  String? _activeConversationId;
  List<AiModelInfo> _models = [];
  List<ChatAttachment> _pendingAttachments = [];

  bool _isInitialized = false;
  bool _isGenerating = false;
  bool _isLoadingModels = false;
  bool _stopRequested = false;
  String? _errorMessage;
  String? _modelsError;
  StreamSubscription<StreamChunkEvent>? _streamSub;

  ChatController({
    StorageService? storage,
    AiApiService? api,
  }) : _storage = storage ?? StorageService(),
       _api = api ?? AiApiService();

  // Getters públicos
  AppSettings get settings => _settings;
  List<Conversation> get conversations => List.unmodifiable(_conversations);
  String? get activeConversationId => _activeConversationId;
  List<AiModelInfo> get models => List.unmodifiable(_models);
  List<ChatAttachment> get pendingAttachments =>
      List.unmodifiable(_pendingAttachments);
  bool get isInitialized => _isInitialized;
  bool get isGenerating => _isGenerating;
  bool get isLoadingModels => _isLoadingModels;
  String? get errorMessage => _errorMessage;
  String? get modelsError => _modelsError;

  Conversation? get activeConversation {
    if (_activeConversationId == null) return null;
    try {
      return _conversations.firstWhere((c) => c.id == _activeConversationId);
    } catch (_) {
      return null;
    }
  }

  List<ChatMessage> get activeMessages => activeConversation?.messages ?? const [];

  AiModelInfo? get selectedModel {
    if (_models.isEmpty) return null;
    if (_settings.selectedModelId != null &&
        _settings.selectedProviderId != null) {
      for (final m in _models) {
        if (m.id == _settings.selectedModelId &&
            m.providerId == _settings.selectedProviderId) {
          return m;
        }
      }
    }
    return _models.firstWhere(
      (m) => m.configured,
      orElse: () => _models.first,
    );
  }

  Future<void> initialize() async {
    _settings = await _storage.loadSettings();
    _conversations = await _storage.loadConversations();
    if (_conversations.isNotEmpty) {
      _activeConversationId = _conversations.first.id;
    }
    _isInitialized = true;
    notifyListeners();
    // Atualiza modelos em segundo plano sem bloquear abertura do app
    unawaited(refreshModels());
  }

  Future<void> refreshModels() async {
    _isLoadingModels = true;
    _modelsError = null;
    notifyListeners();

    try {
      final fetched = await _api.fetchModels(
        serverUrl: _settings.serverUrl,
        authToken: _settings.serverAuthToken,
      );
      _models = fetched;

      // Garante um modelo válido selecionado automaticamente
      if (_models.isNotEmpty) {
        final hasCurrent = _models.any(
          (m) =>
              m.id == _settings.selectedModelId &&
              m.providerId == _settings.selectedProviderId,
        );
        if (!hasCurrent) {
          final firstActive = _models.firstWhere(
            (m) => m.configured,
            orElse: () => _models.first,
          );
          _settings = _settings.copyWith(
            selectedProviderId: firstActive.providerId,
            selectedModelId: firstActive.id,
          );
          await _storage.saveSettings(_settings);
        }
      }
    } catch (e) {
      _modelsError = e.toString();
    } finally {
      _isLoadingModels = false;
      notifyListeners();
    }
  }

  Future<ServerHealth> testConnection(String serverUrl) {
    return _api.checkHealth(serverUrl);
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void startNewConversation() {
    if (_isGenerating) {
      stopGeneration();
    }
    _activeConversationId = null;
    _pendingAttachments = [];
    _errorMessage = null;
    notifyListeners();
  }

  void selectConversation(String id) {
    if (_isGenerating) {
      stopGeneration();
    }
    _activeConversationId = id;
    _pendingAttachments = [];
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> renameConversation(String id, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;

    final idx = _conversations.indexWhere((c) => c.id == id);
    if (idx == -1) return;

    _conversations[idx] = _conversations[idx].copyWith(
      title: trimmed,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _storage.saveConversations(_conversations);
  }

  Future<void> deleteConversation(String id) async {
    _conversations.removeWhere((c) => c.id == id);
    if (_activeConversationId == id) {
      _activeConversationId =
          _conversations.isNotEmpty ? _conversations.first.id : null;
    }
    notifyListeners();
    await _storage.saveConversations(_conversations);
  }

  Future<void> clearAllConversations() async {
    if (_isGenerating) {
      stopGeneration();
    }
    _conversations.clear();
    _activeConversationId = null;
    _pendingAttachments = [];
    notifyListeners();
    await _storage.clearConversations();
  }

  void addAttachment(ChatAttachment attachment) {
    if (_pendingAttachments.length >= 6) {
      _errorMessage = 'Máximo de 6 anexos por mensagem.';
      notifyListeners();
      return;
    }
    _pendingAttachments = [..._pendingAttachments, attachment];
    notifyListeners();
  }

  void removeAttachment(String id) {
    _pendingAttachments =
        _pendingAttachments.where((a) => a.id != id).toList();
    notifyListeners();
  }

  Future<void> selectModel(AiModelInfo model) async {
    _settings = _settings.copyWith(
      selectedProviderId: model.providerId,
      selectedModelId: model.id,
    );
    notifyListeners();
    await _storage.saveSettings(_settings);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    await _storage.saveSettings(_settings);
  }

  Future<void> updateSettings(AppSettings updated) async {
    final serverChanged =
        updated.serverUrl.trim() != _settings.serverUrl.trim() ||
        updated.serverAuthToken.trim() != _settings.serverAuthToken.trim();
    _settings = updated;
    notifyListeners();
    await _storage.saveSettings(_settings);
    if (serverChanged) {
      await refreshModels();
    }
  }

  String _generateTitle(String text, List<ChatAttachment> attachments) {
    final cleaned = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isNotEmpty) {
      return cleaned.length > 42 ? '${cleaned.substring(0, 42)}…' : cleaned;
    }
    if (attachments.isNotEmpty) {
      return attachments.first.name;
    }
    return 'Nova conversa';
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    final attachments = List<ChatAttachment>.from(_pendingAttachments);
    if (text.isEmpty && attachments.isEmpty) return;
    if (_isGenerating) return;

    _errorMessage = null;
    _pendingAttachments = [];

    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      content: text,
      createdAt: now,
      attachments: attachments,
    );

    Conversation conv;
    if (_activeConversationId == null) {
      conv = Conversation(
        id: _uuid.v4(),
        title: _generateTitle(text, attachments),
        messages: [userMsg],
        createdAt: now,
        updatedAt: now,
        modelId: selectedModel?.id,
        providerId: selectedModel?.providerId,
      );
      _conversations.insert(0, conv);
      _activeConversationId = conv.id;
    } else {
      final idx = _conversations.indexWhere((c) => c.id == _activeConversationId);
      if (idx == -1) return;
      conv = _conversations[idx].copyWith(
        messages: [..._conversations[idx].messages, userMsg],
        updatedAt: now,
      );
      _conversations.removeAt(idx);
      _conversations.insert(0, conv);
    }

    await _storage.saveConversations(_conversations);
    await _streamAssistantReply(conv.id);
  }

  /// Regenera a última resposta do assistente mantendo o contexto da conversa.
  Future<void> regenerateLastResponse() async {
    if (_isGenerating || _activeConversationId == null) return;
    final idx = _conversations.indexWhere((c) => c.id == _activeConversationId);
    if (idx == -1) return;

    final messages = List<ChatMessage>.from(_conversations[idx].messages);
    if (messages.isEmpty) return;

    // Remove a última resposta (ou erro) do assistente antes de gerar novamente
    if (messages.last.role == MessageRole.assistant) {
      messages.removeLast();
    }
    if (messages.isEmpty) return;

    _conversations[idx] = _conversations[idx].copyWith(
      messages: messages,
      updatedAt: DateTime.now(),
    );
    _errorMessage = null;
    notifyListeners();
    await _streamAssistantReply(_conversations[idx].id);
  }

  /// Interrompe imediatamente a resposta que está sendo gerada.
  void stopGeneration() {
    if (!_isGenerating) return;
    _stopRequested = true;
    _api.cancelActiveStream();
    _streamSub?.cancel();
    _streamSub = null;
    _finalizeStreamingMessage(wasStopped: true);
  }

  Future<void> _streamAssistantReply(String conversationId) async {
    final idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;

    final model = selectedModel;
    final assistantId = _uuid.v4();
    final assistantPlaceholder = ChatMessage(
      id: assistantId,
      role: MessageRole.assistant,
      content: '',
      createdAt: DateTime.now(),
      isStreaming: true,
      modelId: model?.id,
      providerId: model?.providerId,
    );

    final historyForRequest = List<ChatMessage>.from(_conversations[idx].messages);
    _conversations[idx] = _conversations[idx].copyWith(
      messages: [...historyForRequest, assistantPlaceholder],
      updatedAt: DateTime.now(),
      modelId: model?.id,
      providerId: model?.providerId,
    );

    _isGenerating = true;
    _stopRequested = false;
    notifyListeners();

    final buffer = StringBuffer();
    String? activeProviderId = model?.providerId;
    String? activeModelId = model?.id;

    try {
      final stream = _api.streamChat(
        settings: _settings,
        messages: historyForRequest,
        providerId: model?.providerId,
        modelId: model?.id,
      );

      final completer = Completer<void>();
      _streamSub = stream.listen(
        (event) {
          if (_stopRequested) return;
          switch (event.type) {
            case 'meta':
              activeProviderId = event.providerId ?? activeProviderId;
              activeModelId = event.modelId ?? activeModelId;
              break;
            case 'delta':
              if (event.text != null && event.text!.isNotEmpty) {
                buffer.write(event.text);
                _updateAssistantMessage(
                  conversationId,
                  assistantId,
                  content: buffer.toString(),
                  isStreaming: true,
                  providerId: activeProviderId,
                  modelId: activeModelId,
                );
              }
              break;
            case 'error':
              final errMsg =
                  event.errorMessage ?? 'Erro ao receber resposta da IA.';
              _errorMessage = errMsg;
              _updateAssistantMessage(
                conversationId,
                assistantId,
                content: buffer.isEmpty ? errMsg : '${buffer.toString()}\n\n⚠️ $errMsg',
                isStreaming: false,
                isError: true,
                providerId: activeProviderId,
                modelId: activeModelId,
              );
              break;
            case 'done':
              break;
          }
        },
        onError: (Object error) {
          if (_stopRequested) {
            if (!completer.isCompleted) completer.complete();
            return;
          }
          final msg = error is AiApiException
              ? error.message
              : 'Falha na comunicação com o servidor NOVA AI.';
          _errorMessage = msg;
          _updateAssistantMessage(
            conversationId,
            assistantId,
            content: buffer.isEmpty ? msg : '${buffer.toString()}\n\n⚠️ $msg',
            isStreaming: false,
            isError: true,
            providerId: activeProviderId,
            modelId: activeModelId,
          );
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: true,
      );

      await completer.future;
      if (!_stopRequested) {
        _finalizeStreamingMessage(wasStopped: false);
      }
    } catch (e) {
      if (!_stopRequested) {
        final msg = e is AiApiException ? e.message : e.toString();
        _errorMessage = msg;
        _updateAssistantMessage(
          conversationId,
          assistantId,
          content: buffer.isEmpty ? msg : '${buffer.toString()}\n\n⚠️ $msg',
          isStreaming: false,
          isError: true,
        );
        _isGenerating = false;
        notifyListeners();
        await _storage.saveConversations(_conversations);
      }
    } finally {
      _streamSub = null;
    }
  }

  void _updateAssistantMessage(
    String conversationId,
    String messageId, {
    required String content,
    required bool isStreaming,
    bool isError = false,
    String? providerId,
    String? modelId,
  }) {
    final cIdx = _conversations.indexWhere((c) => c.id == conversationId);
    if (cIdx == -1) return;

    final msgs = List<ChatMessage>.from(_conversations[cIdx].messages);
    final mIdx = msgs.indexWhere((m) => m.id == messageId);
    if (mIdx == -1) return;

    msgs[mIdx] = msgs[mIdx].copyWith(
      content: content,
      isStreaming: isStreaming,
      isError: isError,
      providerId: providerId ?? msgs[mIdx].providerId,
      modelId: modelId ?? msgs[mIdx].modelId,
    );

    _conversations[cIdx] = _conversations[cIdx].copyWith(
      messages: msgs,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
  }

  void _finalizeStreamingMessage({required bool wasStopped}) {
    final activeId = _activeConversationId;
    if (activeId != null) {
      final cIdx = _conversations.indexWhere((c) => c.id == activeId);
      if (cIdx != -1) {
        final msgs = List<ChatMessage>.from(_conversations[cIdx].messages);
        if (msgs.isNotEmpty && msgs.last.isStreaming) {
          final last = msgs.last;
          final finalContent = (wasStopped && last.content.trim().isEmpty)
              ? '_Geração interrompida pelo usuário._'
              : last.content;
          msgs[msgs.length - 1] = last.copyWith(
            content: finalContent,
            isStreaming: false,
          );
          _conversations[cIdx] = _conversations[cIdx].copyWith(
            messages: msgs,
            updatedAt: DateTime.now(),
          );
        }
      }
    }
    _isGenerating = false;
    notifyListeners();
    unawaited(_storage.saveConversations(_conversations));
  }

  @override
  void dispose() {
    _api.cancelActiveStream();
    _streamSub?.cancel();
    super.dispose();
  }
}
