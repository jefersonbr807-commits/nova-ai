import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Identidade visual exclusiva do NOVA AI desenhada em vetor (CustomPainter).
/// Funciona com nitidez perfeita em qualquer densidade de tela Android.
class NovaLogo extends StatelessWidget {
  final double size;
  final bool animate;

  const NovaLogo({
    super.key,
    this.size = 44,
    this.animate = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!animate) {
      return SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(painter: _NovaLogoPainter(rotation: 0)),
      );
    }

    return _AnimatedNovaLogo(size: size);
  }
}

class _AnimatedNovaLogo extends StatefulWidget {
  final double size;
  const _AnimatedNovaLogo({required this.size});

  @override
  State<_AnimatedNovaLogo> createState() => _AnimatedNovaLogoState();
}

class _AnimatedNovaLogoState extends State<_AnimatedNovaLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) => SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _NovaLogoPainter(rotation: _controller.value * 2 * math.pi),
        ),
      ),
    );
  }
}

class _NovaLogoPainter extends CustomPainter {
  final double rotation;
  const _NovaLogoPainter({required this.rotation});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Fundo circular com gradiente índigo-violeta -> ciano
    final bgRect = Rect.fromCircle(center: center, radius: radius);
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF5B3DF5),
          Color(0xFF7C5CFF),
          Color(0xFF22D3EE),
        ],
      ).createShader(bgRect);

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.28),
    );
    canvas.drawRRect(rrect, bgPaint);

    // Anel orbital suave
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    final orbitPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.032;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.72,
        height: size.height * 0.34,
      ),
      orbitPaint,
    );
    // Ponto luminoso na órbita
    canvas.drawCircle(
      Offset(size.width * 0.36, 0),
      size.width * 0.042,
      Paint()..color = Colors.white,
    );
    canvas.restore();

    // Estrela nova central de 4 pontas
    final starPath = Path();
    final outer = size.width * 0.31;
    final inner = size.width * 0.09;
    for (int i = 0; i < 8; i++) {
      final r = i.isEven ? outer : inner;
      final angle = (i * math.pi / 4) - (math.pi / 2);
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        starPath.moveTo(x, y);
      } else {
        starPath.lineTo(x, y);
      }
    }
    starPath.close();

    canvas.drawPath(
      starPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _NovaLogoPainter oldDelegate) =>
      oldDelegate.rotation != rotation;
}
