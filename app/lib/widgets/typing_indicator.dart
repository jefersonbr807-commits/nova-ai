import 'package:flutter/material.dart';
import '../core/theme/nova_theme.dart';

/// Indicador animado de processamento enquanto o modelo gera o primeiro token.
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.nova;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final shift = ((_controller.value + index * 0.22) % 1.0);
            final pulse = shift < 0.5 ? shift * 2 : (1.0 - shift) * 2;
            final scale = 0.72 + (pulse * 0.45);
            final opacity = 0.35 + (pulse * 0.65);

            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.lerp(c.primary, c.accent, index / 2)!
                        .withValues(alpha: opacity),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
