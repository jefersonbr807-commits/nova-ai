import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../core/theme/nova_theme.dart';
import '../models/chat_models.dart';
import 'nova_logo.dart';
import 'typing_indicator.dart';

/// Bolha de mensagem estilizada para usuário e assistente NOVA AI.
/// Suporta Markdown, blocos de código com botão copiar, anexos, copiar resposta e regenerar.
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isLastAssistant;
  final VoidCallback? onRegenerate;

  const MessageBubble({
    super.key,
    required this.message,
    this.isLastAssistant = false,
    this.onRegenerate,
  });

  void _copyText(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(label),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == MessageRole.user;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: isUser ? _buildUserBubble(context) : _buildAssistantBubble(context),
    );
  }

  Widget _buildUserBubble(BuildContext context) {
    final c = context.nova;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.82;

    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.attachments.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: message.attachments
                    .map((att) => _AttachmentPreviewChip(attachment: att))
                    .toList(),
              ),
              const SizedBox(height: 6),
            ],
            if (message.content.isNotEmpty)
              GestureDetector(
                onLongPress: () => _copyText(
                  context,
                  message.content,
                  'Mensagem copiada.',
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [c.primary, Color.lerp(c.primary, c.accent, 0.22)!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(5),
                    ),
                  ),
                  child: SelectableText(
                    message.content,
                    style: TextStyle(
                      color: c.userBubbleText,
                      fontSize: 15,
                      height: 1.42,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssistantBubble(BuildContext context) {
    final c = context.nova;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: NovaLogo(size: 28),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'NOVA AI',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                      letterSpacing: 0.4,
                    ),
                  ),
                  if (message.modelId != null && message.modelId!.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        message.modelId!,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: c.textMuted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: message.isError
                      ? c.danger.withValues(alpha: 0.1)
                      : c.assistantBubble,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(5),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  border: Border.all(
                    color: message.isError
                        ? c.danger.withValues(alpha: 0.45)
                        : c.border,
                  ),
                ),
                child: message.content.isEmpty && message.isStreaming
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: TypingIndicator(),
                      )
                    : _MarkdownBodyView(
                        content: message.isStreaming
                            ? '${message.content} ▍'
                            : message.content,
                        isError: message.isError,
                      ),
              ),
              if (!message.isStreaming && message.content.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ActionButton(
                        icon: Icons.copy_rounded,
                        label: 'Copiar',
                        onTap: () => _copyText(
                          context,
                          message.content,
                          'Resposta copiada!',
                        ),
                      ),
                      if (isLastAssistant && onRegenerate != null) ...[
                        const SizedBox(width: 4),
                        _ActionButton(
                          icon: Icons.refresh_rounded,
                          label: 'Regenerar',
                          onTap: onRegenerate!,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MarkdownBodyView extends StatelessWidget {
  final String content;
  final bool isError;

  const _MarkdownBodyView({required this.content, required this.isError});

  @override
  Widget build(BuildContext context) {
    final c = context.nova;

    return MarkdownBody(
      data: content,
      selectable: true,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      builders: {
        'pre': _CodeBlockBuilder(c: c),
      },
      styleSheet: MarkdownStyleSheet(
        p: TextStyle(
          fontSize: 15,
          height: 1.5,
          color: isError ? c.danger : c.textPrimary,
        ),
        strong: TextStyle(
          fontWeight: FontWeight.w700,
          color: isError ? c.danger : c.textPrimary,
        ),
        em: TextStyle(
          fontStyle: FontStyle.italic,
          color: isError ? c.danger : c.textSecondary,
        ),
        h1: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: c.textPrimary,
        ),
        h2: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: c.textPrimary,
        ),
        h3: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: c.textPrimary,
        ),
        listBullet: TextStyle(color: c.primary, fontSize: 15),
        code: TextStyle(
          fontFamily: 'monospace',
          fontSize: 13.5,
          backgroundColor: c.surfaceElevated,
          color: c.accent,
        ),
        blockquote: TextStyle(color: c.textSecondary),
        blockquoteDecoration: BoxDecoration(
          border: Border(left: BorderSide(color: c.primary, width: 3)),
          color: c.primarySoft,
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(6)),
        ),
        tableBorder: TableBorder.all(color: c.border, width: 1),
        tableHead: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary),
        tableBody: TextStyle(color: c.textSecondary),
      ),
    );
  }
}

class _CodeBlockBuilder extends MarkdownElementBuilder {
  final NovaColors c;
  _CodeBlockBuilder({required this.c});

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    String language = 'código';
    final children = element.children;
    if (children != null && children.isNotEmpty) {
      final first = children.first;
      if (first is md.Element && first.attributes.containsKey('class')) {
        final cls = first.attributes['class'] ?? '';
        if (cls.startsWith('language-')) {
          language = cls.substring(9);
        }
      }
    }

    final codeText = element.textContent.trimRight();

    return Builder(
      builder: (context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: c.codeBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    language,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: codeText));
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text('Código copiado!'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.copy_rounded, size: 13, color: Color(0xFF94A3B8)),
                          SizedBox(width: 4),
                          Text(
                            'Copiar',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                codeText,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  height: 1.45,
                  color: Color(0xFFE2E8F0),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.nova;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14.5, color: c.textMuted),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: c.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentPreviewChip extends StatelessWidget {
  final ChatAttachment attachment;
  const _AttachmentPreviewChip({required this.attachment});

  @override
  Widget build(BuildContext context) {
    final c = context.nova;

    if (attachment.isImage && attachment.dataBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(attachment.dataBase64);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: 140,
            height: 110,
            fit: BoxFit.cover,
          ),
        );
      } catch (_) {}
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.insert_drive_file_rounded, size: 16, color: c.accent),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              attachment.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
