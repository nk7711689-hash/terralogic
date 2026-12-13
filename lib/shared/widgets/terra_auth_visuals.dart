import 'package:flutter/material.dart';

import '../../core/terra_theme.dart';

class TerraLogoMark extends StatelessWidget {
  const TerraLogoMark({super.key, this.size = 88, this.inverted = false});

  final double size;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _TerraLogoPainter(
          strokeColor: inverted ? Colors.white : TerraTheme.forest,
        ),
      ),
    );
  }
}

class TerraBotanicalBackground extends StatelessWidget {
  const TerraBotanicalBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFFF2F7F1)),
        const Positioned.fill(child: CustomPaint(painter: _BotanicalPainter())),
        child,
      ],
    );
  }
}

class TerraAuthHeader extends StatelessWidget {
  const TerraAuthHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 224,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipPath(
              clipper: _AuthHeaderClipper(),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0D4D31), Color(0xFF176B43)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            start: 10,
            top: 3,
            child: leading ?? const SizedBox(width: 44, height: 44),
          ),
          PositionedDirectional(
            end: 10,
            top: 3,
            child: trailing ?? const SizedBox(width: 44, height: 44),
          ),
          PositionedDirectional(
            start: 12,
            bottom: 20,
            child: Icon(
              Icons.eco_rounded,
              size: 78,
              color: Colors.white.withValues(alpha: 0.13),
            ),
          ),
          PositionedDirectional(
            end: 12,
            top: 44,
            child: Icon(
              Icons.spa_rounded,
              size: 72,
              color: Colors.white.withValues(alpha: 0.11),
            ),
          ),
          Positioned(
            top: 38,
            left: 56,
            right: 56,
            child: Column(
              children: [
                const TerraLogoMark(size: 66, inverted: true),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TerraLogoPainter extends CustomPainter {
  const _TerraLogoPainter({required this.strokeColor});

  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    final markPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final cShape = Path()
      ..moveTo(72, 17)
      ..cubicTo(62, 8, 47, 7, 34, 13)
      ..cubicTo(17, 21, 10, 37, 12, 54)
      ..cubicTo(14, 74, 29, 88, 48, 87);
    canvas.drawPath(cShape, markPaint);

    final tPaint = Paint()
      ..color = strokeColor
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(31, 40), const Offset(72, 40), tPaint);
    canvas.drawLine(const Offset(52, 40), const Offset(52, 78), tPaint);

    final tomatoPaint = Paint()..color = const Color(0xFFC94F3E);
    canvas.drawCircle(const Offset(74, 73), 15, tomatoPaint);
    final leafPaint = Paint()..color = const Color(0xFF1E6845);
    final leaves = Path()
      ..moveTo(74, 62)
      ..cubicTo(68, 57, 65, 60, 67, 66)
      ..cubicTo(70, 65, 72, 65, 74, 68)
      ..cubicTo(76, 63, 81, 62, 84, 65)
      ..cubicTo(83, 60, 79, 58, 76, 62)
      ..lineTo(75, 58)
      ..lineTo(73, 58)
      ..close();
    canvas.drawPath(leaves, leafPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TerraLogoPainter oldDelegate) =>
      oldDelegate.strokeColor != strokeColor;
}

class _BotanicalPainter extends CustomPainter {
  const _BotanicalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final branchPaint = Paint()
      ..color = const Color(0xFFB3CABB).withValues(alpha: 0.44)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final leafPaint = Paint()
      ..color = const Color(0xFF9EB9A3).withValues(alpha: 0.28);

    _paintBranch(
      canvas,
      const Offset(18, 245),
      const Offset(82, 44),
      branchPaint,
      leafPaint,
    );
    _paintBranch(
      canvas,
      Offset(size.width - 18, size.height - 230),
      Offset(size.width - 78, size.height - 40),
      branchPaint,
      leafPaint,
    );

    final curvePaint = Paint()
      ..color = const Color(0xFFB3CABB).withValues(alpha: 0.36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final curve = Path()
      ..moveTo(size.width * 0.69, 0)
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.18,
        size.width * 0.72,
        size.height * 0.3,
        size.width,
        size.height * 0.35,
      );
    canvas.drawPath(curve, curvePaint);
    final lowerCurve = Path()
      ..moveTo(0, size.height * 0.76)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.84,
        size.width * 0.14,
        size.height * 0.91,
        size.width * 0.3,
        size.height,
      );
    canvas.drawPath(lowerCurve, curvePaint);
  }

  void _paintBranch(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint branchPaint,
    Paint leafPaint,
  ) {
    final branch = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(
        (start.dx + end.dx) / 2 + 10,
        (start.dy + end.dy) / 2,
        end.dx,
        end.dy,
      );
    canvas.drawPath(branch, branchPaint);

    for (var index = 1; index <= 4; index++) {
      final t = index / 5;
      final point = Offset(
        start.dx + (end.dx - start.dx) * t,
        start.dy + (end.dy - start.dy) * t,
      );
      canvas.save();
      canvas.translate(point.dx, point.dy);
      canvas.rotate(index.isEven ? -0.75 : 0.75);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(8, 0), width: 20, height: 8),
        leafPaint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BotanicalPainter oldDelegate) => false;
}

class _AuthHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.72)
      ..cubicTo(
        size.width * 0.75,
        size.height * 0.88,
        size.width * 0.46,
        size.height * 0.62,
        0,
        size.height * 0.8,
      )
      ..close();
  }

  @override
  bool shouldReclip(covariant _AuthHeaderClipper oldClipper) => false;
}
