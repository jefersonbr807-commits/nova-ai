import 'package:flutter/material.dart';

import '../core/theme/nova_theme.dart';
import '../models/chat_models.dart';
import '../state/chat_controller.dart';
import '../widgets/composer_bar.dart';
import '../widgets/message_bubble.dart';
import '../widgets/nova_drawer.dart';
import '../widgets/welcome_view.dart';
import 'settings_screen.dart';

/// Tela principal de chat do NOVA AI.
class ChatScreen extends StatefulWidget {
  final ChatController controller;
  const ChatScreen({super.key, required this.controller});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _scrollController = ScrollController();
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerUpdate);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdate);
    _scrollController.dispose();
    super.dispose();
  }

  void _onControllerUpdate() {
    final count = widget.controller.activeMessages.length;
    if (count > _lastMessageCount || widget.controller.isGenerating) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    }
    _lastMessageCount = count;
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(controller: widget.controller),
      ),
    );
  }

  void _showModelPicker() {
    final controller = widget.controller;
    final c = context.nova;

    showModalBottomSheet(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: controller,
          builder: (_, _) {
            final models = controller.models;
            final current = controller.selectedModel;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: c.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Selecionar modelo de IA',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Atualizar lista',
                          onPressed: controller.refreshModels,
                          icon: controller.isLoadingModels
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    if (controller.modelsError != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          controller.modelsError!,
                          style: TextStyle(fontSize: 12.5, color: c.danger),
                        ),
                      ),
                    if (models.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Column(
                            children: [
                              Text(
                                'Nenhum modelo carregado do servidor.',
                                style: TextStyle(color: c.textSecondary),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _openSettings();
                                },
                                icon: const Icon(Icons.settings_rounded, size: 18),
                                label: const Text('Configurar servidor'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: models.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, index) {
                            final model = models[index];
                            final selected = current?.uniqueKey == model.uniqueKey;
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: selected ? c.primary : c.border,
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              tileColor: selected ? c.primarySoft : c.background,
                              leading: Icon(
                                model.configured
                                    ? Icons.check_circle_rounded
                                    : Icons.key_off_rounded,
                                color: model.configured ? c.success : c.textMuted,
                              ),
                              title: Text(
                                model.displayName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                '${model.providerName} • ${model.description}'
                                '${model.configured ? '' : ' (sem chave no servidor)'}',
                                style: TextStyle(fontSize: 12, color: c.textMuted),
                              ),
                              trailing: selected
                                  ? Icon(Icons.radio_button_checked, color: c.primary)
                                  : null,
                              onTap: () {
                                controller.selectModel(model);
                                Navigator.pop(ctx);
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.nova;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final messages = widget.controller.activeMessages;
        final activeModel = widget.controller.selectedModel;
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Scaffold(
          drawer: NovaDrawer(
            conversations: widget.controller.conversations,
            activeConversationId: widget.controller.activeConversationId,
            onNewConversation: widget.controller.startNewConversation,
            onSelectConversation: widget.controller.selectConversation,
            onRenameConversation: widget.controller.renameConversation,
            onDeleteConversation: widget.controller.deleteConversation,
            onOpenSettings: _openSettings,
          ),
          appBar: AppBar(
            titleSpacing: 0,
            title: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _showModelPicker,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (activeModel?.configured ?? false)
                            ? c.success
                            : c.danger,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        activeModel?.displayName ?? 'NOVA AI',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: c.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              IconButton(
                tooltip: isDark ? 'Tema claro' : 'Tema escuro',
                onPressed: () => widget.controller.setThemeMode(
                  isDark ? ThemeMode.light : ThemeMode.dark,
                ),
                icon: Icon(
                  isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                  size: 21,
                ),
              ),
              IconButton(
                tooltip: 'Nova conversa',
                onPressed: widget.controller.startNewConversation,
                icon: const Icon(Icons.edit_square, size: 20),
              ),
            ],
          ),
          body: Column(
            children: [
              if (widget.controller.errorMessage != null)
                _ErrorBanner(
                  message: widget.controller.errorMessage!,
                  onDismiss: widget.controller.clearError,
                  onSettings: _openSettings,
                ),
              Expanded(
                child: messages.isEmpty
                    ? WelcomeView(
                        activeModel: activeModel,
                        onPromptSelected: widget.controller.sendMessage,
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.only(top: 8, bottom: 16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final msg = messages[index];
                          final isLastAssistant =
                              index == messages.length - 1 &&
                              msg.role == MessageRole.assistant;
                          return MessageBubble(
                            key: ValueKey(msg.id),
                            message: msg,
                            isLastAssistant: isLastAssistant,
                            onRegenerate: widget.controller.isGenerating
                                ? null
                                : widget.controller.regenerateLastResponse,
                          );
                        },
                      ),
              ),
              ComposerBar(
                isGenerating: widget.controller.isGenerating,
                attachments: widget.controller.pendingAttachments,
                onSend: widget.controller.sendMessage,
                onStop: widget.controller.stopGeneration,
                onAddAttachment: widget.controller.addAttachment,
                onRemoveAttachment: widget.controller.removeAttachment,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;
  final VoidCallback onSettings;

  const _ErrorBanner({
    required this.message,
    required this.onDismiss,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.nova;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: c.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.danger.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: c.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: c.danger),
            ),
          ),
          TextButton(
            onPressed: onSettings,
            child: const Text('Configurar', style: TextStyle(fontSize: 12)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(Icons.close_rounded, size: 16, color: c.danger),
          ),
        ],
      ),
    );
  }
}
