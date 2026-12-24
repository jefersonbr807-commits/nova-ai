import 'package:flutter/material.dart';
import '../core/theme/nova_theme.dart';
import '../models/chat_models.dart';
import 'nova_logo.dart';

/// Menu lateral com identidade NOVA AI, nova conversa, busca e histórico gerenciável.
class NovaDrawer extends StatefulWidget {
  final List<Conversation> conversations;
  final String? activeConversationId;
  final VoidCallback onNewConversation;
  final ValueChanged<String> onSelectConversation;
  final Future<void> Function(String id, String newTitle) onRenameConversation;
  final Future<void> Function(String id) onDeleteConversation;
  final VoidCallback onOpenSettings;

  const NovaDrawer({
    super.key,
    required this.conversations,
    required this.activeConversationId,
    required this.onNewConversation,
    required this.onSelectConversation,
    required this.onRenameConversation,
    required this.onDeleteConversation,
    required this.onOpenSettings,
  });

  @override
  State<NovaDrawer> createState() => _NovaDrawerState();
}

class _NovaDrawerState extends State<NovaDrawer> {
  String _searchQuery = '';

  Future<void> _showRenameDialog(Conversation conv) async {
    final controller = TextEditingController(text: conv.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renomear conversa'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(
            hintText: 'Digite o novo título',
          ),
          onSubmitted: (val) => Navigator.pop(ctx, val),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newTitle != null && newTitle.trim().isNotEmpty) {
      await widget.onRenameConversation(conv.id, newTitle);
    }
  }

  Future<void> _confirmDelete(Conversation conv) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir conversa?'),
        content: Text(
          'A conversa "${conv.title}" será removida permanentemente deste dispositivo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.nova.danger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.onDeleteConversation(conv.id);
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays == 0 && now.day == date.day) {
      final h = date.hour.toString().padLeft(2, '0');
      final m = date.minute.toString().padLeft(2, '0');
      return 'Hoje • $h:$m';
    }
    if (diff.inDays <= 1) return 'Ontem';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.nova;
    final filtered = widget.conversations.where((conv) {
      if (_searchQuery.trim().isEmpty) return true;
      return conv.title.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // Cabeçalho NOVA AI
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
                children: [
                  const NovaLogo(size: 36),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NOVA AI',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        'Assistente inteligente',
                        style: TextStyle(fontSize: 11.5, color: c.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Botão Nova conversa
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onNewConversation();
                  },
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text(
                    'Nova conversa',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: c.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),

            // Campo de busca
            if (widget.conversations.length > 2)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: TextStyle(fontSize: 13.5, color: c.textPrimary),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Buscar conversas...',
                    hintStyle: TextStyle(color: c.textMuted, fontSize: 13.5),
                    prefixIcon: Icon(Icons.search_rounded, size: 18, color: c.textMuted),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),

            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'HISTÓRICO',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: c.textMuted,
                  ),
                ),
              ),
            ),

            // Lista de conversas
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          widget.conversations.isEmpty
                              ? 'Nenhuma conversa ainda.\nComece fazendo uma pergunta!'
                              : 'Nenhuma conversa encontrada.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.textMuted, fontSize: 13),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final conv = filtered[index];
                        final isSelected = conv.id == widget.activeConversationId;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          decoration: BoxDecoration(
                            color: isSelected ? c.primarySoft : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? c.primary.withValues(alpha: 0.4)
                                  : Colors.transparent,
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            contentPadding:
                                const EdgeInsets.only(left: 12, right: 4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 17,
                              color: isSelected ? c.primary : c.textMuted,
                            ),
                            title: Text(
                              conv.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: c.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              _formatDate(conv.updatedAt),
                              style: TextStyle(fontSize: 11, color: c.textMuted),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onSelectConversation(conv.id);
                            },
                            trailing: PopupMenuButton<String>(
                              icon: Icon(
                                Icons.more_vert_rounded,
                                size: 18,
                                color: c.textMuted,
                              ),
                              onSelected: (value) {
                                if (value == 'rename') {
                                  _showRenameDialog(conv);
                                } else if (value == 'delete') {
                                  _confirmDelete(conv);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_rounded, size: 18),
                                      SizedBox(width: 8),
                                      Text('Renomear'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      Icon(Icons.delete_outline_rounded, size: 18),
                                      SizedBox(width: 8),
                                      Text('Excluir'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            const Divider(),
            // Configurações
            ListTile(
              leading: Icon(Icons.settings_rounded, color: c.textSecondary),
              title: Text(
                'Configurações',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              subtitle: Text(
                'Servidor, modelos e tema',
                style: TextStyle(fontSize: 11.5, color: c.textMuted),
              ),
              onTap: () {
                Navigator.pop(context);
                widget.onOpenSettings();
              },
            ),
          ],
        ),
      ),
    );
  }
}
