import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_models.dart';

/// Persistência local para histórico de conversas e configurações do usuário.
class StorageService {
  static const _kServerUrl = 'nova_server_url';
  static const _kServerAuthToken = 'nova_server_auth_token';
  static const _kProviderId = 'nova_provider_id';
  static const _kModelId = 'nova_model_id';
  static const _kTemperature = 'nova_temperature';
  static const _kSystemPrompt = 'nova_system_prompt';
  static const _kThemeMode = 'nova_theme_mode';
  static const _kConversationsFile = 'nova_conversations.json';

  Future<File> _getConversationsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_kConversationsFile');
  }

  Future<List<Conversation>> loadConversations() async {
    try {
      final file = await _getConversationsFile();
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      final conversations = decoded
          .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
          .toList();
      conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return conversations;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveConversations(List<Conversation> conversations) async {
    final file = await _getConversationsFile();
    final jsonList = conversations.map((c) => c.toJson()).toList();
    await file.writeAsString(jsonEncode(jsonList), flush: true);
  }

  Future<void> clearConversations() async {
    final file = await _getConversationsFile();
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt(_kThemeMode);
    ThemeMode themeMode = ThemeMode.dark;
    if (themeIndex != null &&
        themeIndex >= 0 &&
        themeIndex < ThemeMode.values.length) {
      themeMode = ThemeMode.values[themeIndex];
    }

    return AppSettings(
      serverUrl: prefs.getString(_kServerUrl) ?? 'http://10.0.2.2:3000',
      serverAuthToken: prefs.getString(_kServerAuthToken) ?? '',
      selectedProviderId: prefs.getString(_kProviderId),
      selectedModelId: prefs.getString(_kModelId),
      temperature: prefs.getDouble(_kTemperature) ?? 0.7,
      systemPrompt: prefs.getString(_kSystemPrompt) ?? '',
      themeMode: themeMode,
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kServerUrl, settings.serverUrl.trim());
    await prefs.setString(_kServerAuthToken, settings.serverAuthToken.trim());
    if (settings.selectedProviderId != null) {
      await prefs.setString(_kProviderId, settings.selectedProviderId!);
    }
    if (settings.selectedModelId != null) {
      await prefs.setString(_kModelId, settings.selectedModelId!);
    }
    await prefs.setDouble(_kTemperature, settings.temperature);
    await prefs.setString(_kSystemPrompt, settings.systemPrompt);
    await prefs.setInt(_kThemeMode, settings.themeMode.index);
  }
}
