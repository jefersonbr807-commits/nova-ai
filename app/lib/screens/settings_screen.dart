import 'package:flutter/material.dart';
import '../core/theme/nova_theme.dart';
import '../services/ai_api_service.dart';
import '../state/chat_controller.dart';

/// Tela de configurações: URL do servidor, token opcional, seleção de modelo,
/// temperatura, prompt de sistema, tema escuro/claro e limpeza de histórico.
class SettingsScreen extends StatefulWidget {
  final ChatController controller;
  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _urlController;
  late final TextEditingController _tokenController;
  late final TextEditingController _systemPromptController;
  late double _temperature;
  late ThemeMode _themeMode;
  bool _obscureToken = true;
  bool _testingConnection = false;
  ServerHealth? _healthResult;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _urlController = TextEditingController(text: s.serverUrl);
    _tokenController = TextEditingController(text: s.serverAuthToken);
    _systemPromptController = TextEditingController(text: s.systemPrompt);
    _temperature = s.temperature;
    _themeMode = s.themeMode;
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    _systemPromptController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testingConnection = true;
      _healthResult = null;
    });
    final res = await widget.controller.testConnection(_urlController.text);
    if (!mounted) return;
    setState(() {
      _testingConnection = false;
      _healthResult = res;
    });
  }

  Future<void> _save() async {
    final updated = widget.controller.settings.copyWith(
      serverUrl: _urlController.text.trim(),
      serverAuthToken: _tokenController.text.trim(),
      systemPrompt: _systemPromptController.text.trim(),
      temperature: _temperature,
      themeMode: _themeMode,
    );
    await widget.controller.updateSettings(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Configurações salvas!')),
    );
    Navigator.pop(context);
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Limpar todo o histórico?'),
        content: const Text(
          'Todas as conversas salvas neste dispositivo serão excluídas permanentemente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.nova.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Limpar tudo'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.clearAllConversations();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Histórico apagado.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.nova;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Configurações',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: c.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Salvar'),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionHeader(title: 'Aparência', icon: Icons.palette_rounded),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_rounded, size: 18),
                    label: Text('Escuro'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_rounded, size: 18),
                    label: Text('Claro'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_rounded, size: 18),
                    label: Text('Sistema'),
                  ),
                ],
                selected: {_themeMode},
                onSelectionChanged: (values) {
                  final next = values.first;
                  setState(() => _themeMode = next);
                  widget.controller.setThemeMode(next);
                },
              ),

              const SizedBox(height: 24),
              _SectionHeader(
                title: 'Servidor de IA (seguro)',
                icon: Icons.dns_rounded,
              ),
              const SizedBox(height: 6),
              Text(
                'As chaves de API ficam protegidas exclusivamente no servidor backend, nunca dentro do APK.',
                style: TextStyle(fontSize: 12.5, color: c.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL do servidor NOVA AI',
                  hintText: 'http://10.0.2.2:3000',
                  helperText:
                      'Emulador: http://10.0.2.2:3000 • Celular físico: http://SEU_IP:3000 ou HTTPS',
                  helperMaxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _tokenController,
                obscureText: _obscureToken,
                decoration: InputDecoration(
                  labelText: 'Token de acesso do servidor (opcional)',
                  hintText: 'SERVER_AUTH_TOKEN se configurado no backend',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureToken
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                    ),
                    onPressed: () =>
                        setState(() => _obscureToken = !_obscureToken),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _testingConnection ? null : _testConnection,
                    icon: _testingConnection
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering_rounded, size: 18),
                    label: const Text('Testar conexão'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: widget.controller.refreshModels,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Atualizar modelos'),
                  ),
                ],
              ),
              if (_healthResult != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (_healthResult!.ok && _healthResult!.hasAnyProvider
                            ? c.success
                            : c.danger)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (_healthResult!.ok && _healthResult!.hasAnyProvider
                              ? c.success
                              : c.danger)
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _healthResult!.message,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _healthResult!.ok && _healthResult!.hasAnyProvider
                          ? c.success
                          : c.danger,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),
              _SectionHeader(
                title: 'Modelo & Comportamento',
                icon: Icons.tune_rounded,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Criatividade (Temperatura)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    _temperature.toStringAsFixed(1),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _temperature,
                min: 0.0,
                max: 1.5,
                divisions: 15,
                onChanged: (v) => setState(() => _temperature = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _systemPromptController,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Instruções personalizadas (opcional)',
                  hintText:
                      'Ex.: Responda sempre de forma objetiva e use exemplos em Dart.',
                ),
              ),

              const SizedBox(height: 24),
              _SectionHeader(
                title: 'Dados e Privacidade',
                icon: Icons.shield_outlined,
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: c.border),
                ),
                tileColor: c.surface,
                leading: Icon(Icons.delete_sweep_rounded, color: c.danger),
                title: Text(
                  'Limpar histórico de conversas',
                  style: TextStyle(color: c.danger, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${widget.controller.conversations.length} conversa(s) salva(s) localmente',
                  style: TextStyle(fontSize: 12, color: c.textMuted),
                ),
                onTap: _confirmClearHistory,
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final c = context.nova;
    return Row(
      children: [
        Icon(icon, size: 18, color: c.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: c.textPrimary,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}
