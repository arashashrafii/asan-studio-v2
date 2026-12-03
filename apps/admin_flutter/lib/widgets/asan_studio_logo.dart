import 'package:flutter/material.dart';

/// Renders the Asan Studio brand mark without an image-decoding dependency.
/// Geometry and gradients match the SVG assets in assets/branding/.
class AsanStudioLogo extends StatelessWidget {
  final double height;
  final bool iconOnly;

  const AsanStudioLogo({
    super.key,
    this.height = 48,
    this.iconOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final icon = SizedBox(
      width: height,
      height: height,
      child: const CustomPaint(painter: _AsanMarkPainter()),
    );

    return Semantics(
      label: 'Asan Studio',
      image: true,
      excludeSemantics: true,
      child: iconOnly
          ? icon
          : Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  SizedBox(width: height * 0.2),
                  Text.rich(
                    const TextSpan(
                      children: [
                        TextSpan(
                          text: 'Asan',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(
                          text: ' Studio',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    textScaler: MediaQuery.textScalerOf(context),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: height * 0.43,
                      letterSpacing: -0.4,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _AsanMarkPainter extends CustomPainter {
  const _AsanMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // A light tile ensures the symbol remains visible on both app surfaces.
    final tile = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.23),
    );
    canvas.drawRRect(
      tile,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFEEF1FF)],
        ).createShader(Offset.zero & size),
    );

    canvas.save();
    canvas.translate(size.width * 0.09, size.height * 0.09);
    canvas.scale(size.width * 0.82 / 320, size.height * 0.82 / 320);

    final rect = const Rect.fromLTWH(0, 0, 320, 320);
    final blue = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF0754D9), Color(0xFF225FF3), Color(0xFF6333EC)],
      ).createShader(rect);
    final violet = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFD747FB), Color(0xFFA63DF8), Color(0xFF6332EA)],
      ).createShader(rect);
    final cyan = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF058DE9), Color(0xFF07BAED), Color(0xFF09DFDB)],
      ).createShader(rect);

    final left = Path()
      ..moveTo(35, 252)
      ..lineTo(151, 47)
      ..cubicTo(169, 16, 192, 18, 215, 36)
      ..lineTo(242, 66)
      ..lineTo(196, 154)
      ..lineTo(176, 121)
      ..cubicTo(170, 112, 162, 111, 156, 122)
      ..lineTo(89, 276)
      ..cubicTo(80, 297, 58, 304, 41, 295)
      ..cubicTo(24, 286, 24, 270, 35, 252)
      ..close();
    canvas.drawPath(left, blue);

    final right = Path()
      ..moveTo(140, 71)
      ..lineTo(153, 47)
      ..cubicTo(171, 15, 207, 13, 231, 38)
      ..cubicTo(237, 45, 244, 56, 250, 67)
      ..lineTo(295, 157)
      ..cubicTo(306, 178, 303, 194, 286, 202)
      ..cubicTo(268, 211, 251, 202, 242, 185)
      ..lineTo(193, 101)
      ..cubicTo(184, 86, 172, 80, 155, 98)
      ..close();
    canvas.drawPath(right, violet);

    final base = Path()
      ..moveTo(94, 269)
      ..cubicTo(146, 223, 214, 200, 285, 197)
      ..cubicTo(289, 189, 292, 177, 292, 167)
      ..cubicTo(320, 211, 321, 250, 294, 273)
      ..cubicTo(280, 286, 260, 288, 239, 282)
      ..cubicTo(182, 265, 134, 261, 94, 269)
      ..close();
    canvas.drawPath(base, cyan);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
