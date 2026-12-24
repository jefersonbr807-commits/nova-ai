import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_ai/core/theme/nova_theme.dart';
import 'package:nova_ai/models/chat_models.dart';
import 'package:nova_ai/services/ai_api_service.dart';
import 'package:nova_ai/widgets/composer_bar.dart';
import 'package:nova_ai/widgets/welcome_view.dart';

void main() {
  group('AiApiService.parseSseBlock', () {
    test('parses delta SSE event correctly', () {
      const raw = 'data: {"type":"delta","text":"Olá mundo!"}';
      final event = AiApiService.parseSseBlock(raw);
      expect(event, isNotNull);
      expect(event!.type, 'delta');
      expect(event.text, 'Olá mundo!');
    });

    test('parses meta SSE event correctly', () {
      const raw =
          'data: {"type":"meta","providerId":"gemini","modelId":"gemini-2.5-flash"}';
      final event = AiApiService.parseSseBlock(raw);
      expect(event, isNotNull);
      expect(event!.type, 'meta');
      expect(event.providerId, 'gemini');
      expect(event.modelId, 'gemini-2.5-flash');
    });

    test('parses error SSE event correctly', () {
      const raw =
          'data: {"type":"error","code":"UPSTREAM_ERROR","message":"Chave inválida"}';
      final event = AiApiService.parseSseBlock(raw);
      expect(event, isNotNull);
      expect(event!.type, 'error');
      expect(event.errorMessage, 'Chave inválida');
    });

    test('returns null for empty or invalid SSE block', () {
      expect(AiApiService.parseSseBlock(': comment'), isNull);
      expect(AiApiService.parseSseBlock('data: {bad json'), isNull);
    });
  });

  group('Conversation serialization', () {
    test('round-trips conversation and messages through JSON', () {
      final now = DateTime(2026, 12, 24, 10, 30);
      final conv = Conversation(
        id: 'conv-1',
        title: 'Teste NOVA AI',
        createdAt: now,
        updatedAt: now,
        modelId: 'gemini-2.5-flash',
        providerId: 'gemini',
        messages: [
          ChatMessage(
            id: 'm1',
            role: MessageRole.user,
            content: 'Explique recursão',
            createdAt: now,
          ),
          ChatMessage(
            id: 'm2',
            role: MessageRole.assistant,
            content: 'Recursão é quando uma função chama a si mesma.',
            createdAt: now,
            modelId: 'gemini-2.5-flash',
          ),
        ],
      );

      final restored = Conversation.fromJson(conv.toJson());
      expect(restored.id, 'conv-1');
      expect(restored.title, 'Teste NOVA AI');
      expect(restored.messages.length, 2);
      expect(restored.messages[0].role, MessageRole.user);
      expect(restored.messages[1].content, contains('função chama a si mesma'));
    });
  });

  group('NOVA AI widgets', () {
    testWidgets('WelcomeView renders identity and triggers prompt callback',
        (tester) async {
      String? tappedPrompt;
      await tester.pumpWidget(
        MaterialApp(
          theme: NovaTheme.dark(),
          home: Scaffold(
            body: WelcomeView(
              activeModel: const AiModelInfo(
                id: 'gemini-2.5-flash',
                providerId: 'gemini',
                providerName: 'Google Gemini',
                displayName: 'Gemini 2.5 Flash',
                description: 'Rápido',
                supportsVision: true,
                configured: true,
              ),
              onPromptSelected: (p) => tappedPrompt = p,
            ),
          ),
        ),
      );

      expect(find.text('NOVA AI'), findsOneWidget);
      expect(find.text('Programação'), findsOneWidget);
      await tester.tap(find.text('Programação'));
      await tester.pump();
      expect(tappedPrompt, isNotNull);
      expect(tappedPrompt, contains('Dart'));
    });

    testWidgets('ComposerBar sends message and toggles stop button',
        (tester) async {
      String? sentText;
      bool stopped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: NovaTheme.light(),
          home: Scaffold(
            body: ComposerBar(
              isGenerating: false,
              attachments: const [],
              onSend: (text) => sentText = text,
              onStop: () => stopped = true,
              onAddAttachment: (_) {},
              onRemoveAttachment: (_) {},
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'Olá NOVA AI');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      expect(sentText, 'Olá NOVA AI');

      // Renderiza no modo gerando e testa botão de interromper
      await tester.pumpWidget(
        MaterialApp(
          theme: NovaTheme.dark(),
          home: Scaffold(
            body: ComposerBar(
              isGenerating: true,
              attachments: const [],
              onSend: (_) {},
              onStop: () => stopped = true,
              onAddAttachment: (_) {},
              onRemoveAttachment: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.stop_rounded));
      await tester.pump();
      expect(stopped, isTrue);
    });
  });
}
