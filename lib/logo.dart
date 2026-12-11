import 'package:flutter/material.dart';

/// Font bundled in assets/fonts (Space Mono Bold, SIL Open Font Licence).
const String kMonoFont = 'SpaceMono';

// One block of the pixel ö: column, row, colour. Grid is 5 wide, 6 tall:
// row 0 = the two dots, row 1 = gap, rows 2-5 = the ring.
const List<(int, int, int)> _blocks = [
  (1, 0, 0xFFFFC93C), (3, 0, 0xFFEF6F6C), // dots
  (1, 2, 0xFF8DB4F5), (2, 2, 0xFF6A9BEC), (3, 2, 0xFF4A7BD0),
  (0, 3, 0xFF6A9BEC), (4, 3, 0xFF4A7BD0),
  (0, 4, 0xFF4A7BD0), (4, 4, 0xFF2F5FA7), // deep blue
  (1, 5, 0xFF4A7BD0), (2, 5, 0xFF3A69BB), (3, 5, 0xFF2F5FA7),
];

class _PixelOePainter extends CustomPainter {
  const _PixelOePainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 5;
    final gap = cell * 0.04;
    final radius = Radius.circular(cell * 0.14);
    final shadow = Paint()
      ..color = (dark ? Colors.black : const Color(0xFF1B3A73))
          .withOpacity(dark ? 0.45 : 0.28);
    RRect block(int c, int r, double dx) => RRect.fromRectAndRadius(
          Rect.fromLTWH(c * cell + gap + dx, r * cell + gap + dx,
              cell - 2 * gap, cell - 2 * gap),
          radius,
        );
    for (final b in _blocks) {
      canvas.drawRRect(block(b.$1, b.$2, cell * 0.25), shadow);
    }
    for (final b in _blocks) {
      canvas.drawRRect(block(b.$1, b.$2, 0), Paint()..color = Color(b.$3));
    }
  }

  @override
  bool shouldRepaint(_PixelOePainter old) => old.dark != dark;
}

/// The pixel ö on its own. [height] is the full height including the dots.
class PixelOe extends StatelessWidget {
  const PixelOe({super.key, required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: height * 5 / 6,
      height: height,
      child: CustomPaint(painter: _PixelOePainter(dark: dark)),
    );
  }
}

/// "Wörterbuch" in Space Mono with the pixel ö. The ö is sized to the font's
/// lowercase height (0.496 em) and placed on the text baseline, which is
/// measured from the font, so ring and letters line up.
/// [dy] nudges the ö: a positive value moves it down (in units of font size).
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 22, this.color, this.dy = 0});
  final double size;
  final Color? color;
  final double dy;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final fs = scaler.scale(size);
    final style = TextStyle(
      fontFamily: kMonoFont,
      fontWeight: FontWeight.w700,
      fontSize: size,
      height: 1.2,
      color: color ?? Theme.of(context).colorScheme.onSurface,
    );
    final tp = TextPainter(
      text: TextSpan(text: 'W', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final textHeight = tp.height;
    tp.dispose();

    final h = fs * 0.744; // 1.5 x x-height: the 4-row ring equals the x-height
    final w = h * 5 / 6;
    final gap = fs * 0.1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('W', style: style),
        SizedBox(width: gap),
        SizedBox(
          width: w,
          height: textHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: baseline - h + dy * fs,
                child: PixelOe(height: h),
              ),
            ],
          ),
        ),
        SizedBox(width: gap),
        Text('rterbuch', style: style),
      ],
    );
  }
}

/// The big logo tile for the first-launch screen: dark square, pixel ö.
class LogoTile extends StatelessWidget {
  const LogoTile({super.key, this.size = 112});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF1E2029),
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      alignment: Alignment.center,
      child: PixelOe(height: size * 0.62),
    );
  }
}
