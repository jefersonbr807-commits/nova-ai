import 'package:flutter/material.dart';

enum MessageRole { user, assistant, system }

class ChatAttachment {
  final String id;
  final String name;
  final String mimeType;
  final String dataBase64;
  final int sizeBytes;

  const ChatAttachment({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.dataBase64,
    required this.sizeBytes,
  });

  bool get isImage => mimeType.toLowerCase().startsWith('image/');

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Map<String, dynamic> toJson({bool includeData = true}) => {
    'id': id,
    'name': name,
    'mimeType': mimeType,
    'sizeBytes': sizeBytes,
    if (includeData) 'dataBase64': dataBase64,
  };

  factory ChatAttachment.fromJson(Map<String, dynamic> json) => ChatAttachment(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'arquivo',
    mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
    dataBase64: json['dataBase64'] as String? ?? '',
    sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
  );
}

class ChatMessage {
  final String id;
  final MessageRole role;
  final String content;
  final DateTime createdAt;
  final List<ChatAttachment> attachments;
  final bool isStreaming;
  final bool isError;
  final String? modelId;
  final String? providerId;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.attachments = const [],
    this.isStreaming = false,
    this.isError = false,
    this.modelId,
    this.providerId,
  });

  ChatMessage copyWith({
    String? id,
    MessageRole? role,
    String? content,
    DateTime? createdAt,
    List<ChatAttachment>? attachments,
    bool? isStreaming,
    bool? isError,
    String? modelId,
    String? providerId,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      attachments: attachments ?? this.attachments,
      isStreaming: isStreaming ?? this.isStreaming,
      isError: isError ?? this.isError,
      modelId: modelId ?? this.modelId,
      providerId: providerId ?? this.providerId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role.name,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
    'attachments': attachments.map((a) => a.toJson(includeData: true)).toList(),
    'isError': isError,
    'modelId': modelId,
    'providerId': providerId,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    role: MessageRole.values.firstWhere(
      (r) => r.name == json['role'],
      orElse: () => MessageRole.user,
    ),
    content: json['content'] as String? ?? '',
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    attachments: (json['attachments'] as List<dynamic>? ?? [])
        .map((e) => ChatAttachment.fromJson(e as Map<String, dynamic>))
        .toList(),
    isError: json['isError'] as bool? ?? false,
    modelId: json['modelId'] as String?,
    providerId: json['providerId'] as String?,
  );
}

class Conversation {
  final String id;
  final String title;
  final List<ChatMessage> messages;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? modelId;
  final String? providerId;

  const Conversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.createdAt,
    required this.updatedAt,
    this.modelId,
    this.providerId,
  });

  Conversation copyWith({
    String? id,
    String? title,
    List<ChatMessage>? messages,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? modelId,
    String? providerId,
  }) {
    return Conversation(
      id: id ?? this.id,
      title: title ?? this.title,
      messages: messages ?? this.messages,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      modelId: modelId ?? this.modelId,
      providerId: providerId ?? this.providerId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'messages': messages.map((m) => m.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'modelId': modelId,
    'providerId': providerId,
  };

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
    id: json['id'] as String,
    title: json['title'] as String? ?? 'Nova conversa',
    messages: (json['messages'] as List<dynamic>? ?? [])
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList(),
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
    modelId: json['modelId'] as String?,
    providerId: json['providerId'] as String?,
  );
}

class AiModelInfo {
  final String id;
  final String providerId;
  final String providerName;
  final String displayName;
  final String description;
  final bool supportsVision;
  final bool configured;

  const AiModelInfo({
    required this.id,
    required this.providerId,
    required this.providerName,
    required this.displayName,
    required this.description,
    required this.supportsVision,
    required this.configured,
  });

  String get uniqueKey => '$providerId::$id';

  factory AiModelInfo.fromJson(Map<String, dynamic> json) => AiModelInfo(
    id: json['id'] as String? ?? '',
    providerId: json['providerId'] as String? ?? '',
    providerName: json['providerName'] as String? ?? '',
    displayName: json['displayName'] as String? ?? json['id'] as String? ?? '',
    description: json['description'] as String? ?? '',
    supportsVision: json['supportsVision'] as bool? ?? false,
    configured: json['configured'] as bool? ?? false,
  );
}

class AppSettings {
  /// URL padrão para emulador Android (10.0.2.2 aponta para localhost da máquina host).
  /// Em celular físico, configure o IP da rede local ou o domínio HTTPS do servidor.
  final String serverUrl;
  final String serverAuthToken;
  final String? selectedProviderId;
  final String? selectedModelId;
  final double temperature;
  final String systemPrompt;
  final ThemeMode themeMode;

  const AppSettings({
    this.serverUrl = 'http://10.0.2.2:3000',
    this.serverAuthToken = '',
    this.selectedProviderId,
    this.selectedModelId,
    this.temperature = 0.7,
    this.systemPrompt = '',
    this.themeMode = ThemeMode.dark,
  });

  AppSettings copyWith({
    String? serverUrl,
    String? serverAuthToken,
    String? selectedProviderId,
    String? selectedModelId,
    double? temperature,
    String? systemPrompt,
    ThemeMode? themeMode,
  }) {
    return AppSettings(
      serverUrl: serverUrl ?? this.serverUrl,
      serverAuthToken: serverAuthToken ?? this.serverAuthToken,
      selectedProviderId: selectedProviderId ?? this.selectedProviderId,
      selectedModelId: selectedModelId ?? this.selectedModelId,
      temperature: temperature ?? this.temperature,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}
