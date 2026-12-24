import 'package:flutter/material.dart';
import '../core/theme/nova_theme.dart';
import '../models/chat_models.dart';
import 'nova_logo.dart';

class _SuggestionItem {
  final IconData icon;
  final String title;
  final String prompt;

  const _SuggestionItem({
    required this.icon,
    required this.title,
    required this.prompt,
  });
}

const _suggestions = [
  _SuggestionItem(
    icon: Icons.code_rounded,
    title: 'Programação',
    prompt: 'Crie uma função em Dart para validar CPF com explicação passo a passo.',
  ),
  _SuggestionItem(
    icon: Icons.calculate_rounded,
    title: 'Matemática',
    prompt: 'Resolva a equação 2x² - 7x + 3 = 0 mostrando todo o desenvolvimento.',
  ),
  _SuggestionItem(
    icon: Icons.auto_awesome_rounded,
    title: 'Escrever e criar',
    prompt: 'Escreva uma mensagem profissional e cativante para apresentar um novo aplicativo de IA.',
  ),
  _SuggestionItem(
    icon: Icons.psychology_rounded,
    title: 'Explicar conceito',
    prompt: 'Explique de forma simples como funcionam os modelos de linguagem (LLMs).',
  ),
];

/// Tela inicial minimalista com identidade visual própria do NOVA AI.
class WelcomeView extends StatelessWidget {
  final AiModelInfo? activeModel;
  final ValueChanged<String> onPromptSelected;

  const WelcomeView({
    super.key,
    required this.activeModel,
    required this.onPromptSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.nova;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Emblema com brilho sutil
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      c.primary.withValues(alpha: 0.28),
                      c.accent.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: const NovaLogo(size: 72, animate: true),
              ),
              const SizedBox(height: 20),
              Text(
                'NOVA AI',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Inteligência artificial rápida, clara e pronta para ajudar você em código, matemática, ideias e muito mais.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: c.textSecondary,
                ),
              ),
              if (activeModel != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: c.surfaceElevated,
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
                          color: activeModel!.configured ? c.success : c.danger,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${activeModel!.displayName} • ${activeModel!.providerName}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _suggestions.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.38,
                ),
                itemBuilder: (context, index) {
                  final item = _suggestions[index];
                  return _SuggestionCard(
                    item: item,
                    onTap: () => onPromptSelected(item.prompt),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  final _SuggestionItem item;
  final VoidCallback onTap;

  const _SuggestionCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.nova;

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, size: 18, color: c.primary),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.prompt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.25,
                      color: c.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
