import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/theme/nova_theme.dart';
import '../models/chat_models.dart';

/// Barra inferior de mensagem com anexo de arquivos, campo expansível
/// e botão inteligente que alterna entre Enviar e Interromper.
class ComposerBar extends StatefulWidget {
  final bool isGenerating;
  final List<ChatAttachment> attachments;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;
  final ValueChanged<ChatAttachment> onAddAttachment;
  final ValueChanged<String> onRemoveAttachment;

  const ComposerBar({
    super.key,
    required this.isGenerating,
    required this.attachments,
    required this.onSend,
    required this.onStop,
    required this.onAddAttachment,
    required this.onRemoveAttachment,
  });

  @override
  State<ComposerBar> createState() => _ComposerBarState();
}

class _ComposerBarState extends State<ComposerBar> {
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _textController.addListener(() {
      final has = _textController.text.trim().isNotEmpty;
      if (has != _hasText) {
        setState(() => _hasText = has);
      }
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _guessMimeType(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    const map = {
      'png': 'image/png',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'txt': 'text/plain',
      'md': 'text/markdown',
      'csv': 'text/csv',
      'json': 'application/json',
      'xml': 'application/xml',
      'yaml': 'application/x-yaml',
      'yml': 'application/x-yaml',
      'pdf': 'application/pdf',
      'dart': 'text/plain',
      'py': 'text/plain',
      'js': 'text/javascript',
      'ts': 'text/plain',
      'html': 'text/html',
      'css': 'text/css',
      'sql': 'text/plain',
    };
    return map[ext] ?? 'application/octet-stream';
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'png', 'jpg', 'jpeg', 'webp', 'gif',
          'txt', 'md', 'csv', 'json', 'xml', 'yaml', 'yml',
          'dart', 'py', 'js', 'ts', 'html', 'css', 'sql', 'pdf',
        ],
      );
      if (files.isEmpty) return;

      final file = files.first;
      List<int>? bytes = await file.readAsBytes();

      // Limite de 8 MB por arquivo
      if (bytes.length > 8 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Arquivo muito grande. Limite máximo: 8 MB.'),
          ),
        );
        return;
      }

      final attachment = ChatAttachment(
        id: const Uuid().v4(),
        name: file.name,
        mimeType: _guessMimeType(file.name),
        dataBase64: base64Encode(bytes),
        sizeBytes: bytes.length,
      );
      widget.onAddAttachment(attachment);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível anexar o arquivo: $e')),
      );
    }
  }

  void _handleSend() {
    if (widget.isGenerating) {
      widget.onStop();
      return;
    }
    final text = _textController.text.trim();
    if (text.isEmpty && widget.attachments.isEmpty) return;
    _textController.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.nova;
    final canSend = _hasText || widget.attachments.isNotEmpty;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(
          color: c.background,
          border: Border(top: BorderSide(color: c.border.withValues(alpha: 0.6))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.attachments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final att = widget.attachments[index];
                      return Container(
                        padding: const EdgeInsets.only(left: 10, right: 4),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              att.isImage
                                  ? Icons.image_rounded
                                  : Icons.description_rounded,
                              size: 15,
                              color: c.accent,
                            ),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 140),
                              child: Text(
                                att.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: c.textPrimary),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: c.textMuted,
                              ),
                              onPressed: () => widget.onRemoveAttachment(att.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            Container(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: c.border),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Anexar arquivo',
                    onPressed: widget.isGenerating ? null : _pickFile,
                    icon: Icon(
                      Icons.attach_file_rounded,
                      color: widget.isGenerating ? c.textMuted : c.textSecondary,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      focusNode: _focusNode,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      style: TextStyle(color: c.textPrimary, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'Pergunte qualquer coisa ao NOVA AI...',
                        hintStyle: TextStyle(color: c.textMuted, fontSize: 14.5),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3, right: 2),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.isGenerating
                            ? c.danger
                            : (canSend ? c.primary : c.surfaceElevated),
                      ),
                      child: IconButton(
                        tooltip: widget.isGenerating
                            ? 'Interromper resposta'
                            : 'Enviar mensagem',
                        onPressed: widget.isGenerating || canSend ? _handleSend : null,
                        icon: Icon(
                          widget.isGenerating
                              ? Icons.stop_rounded
                              : Icons.arrow_upward_rounded,
                          size: 20,
                          color: widget.isGenerating || canSend
                              ? Colors.white
                              : c.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
