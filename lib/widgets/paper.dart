// Papír ze sešitu: čtverečkovaný (přijímačky) nebo linkovaný s okrajem (maturita),
// a „červená tužka“ pro hodnocení.
import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

enum PaperKind { squared, lined }

class PaperSheet extends StatelessWidget {
  const PaperSheet({super.key, required this.kind, required this.child, this.padding = const EdgeInsets.all(20)});
  final PaperKind kind;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C2029) : Colors.white,
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [
          BoxShadow(color: Color(0x14000000), offset: Offset(0, 1), blurRadius: 1),
          BoxShadow(color: Color(0x0F1D3378), offset: Offset(3, 6), blurRadius: 14),
        ],
      ),
      child: CustomPaint(
        painter: _PaperPainter(kind, dark),
        child: Padding(
          padding: kind == PaperKind.lined ? padding.copyWith(left: padding.left + 28) : padding,
          child: child,
        ),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  _PaperPainter(this.kind, this.dark);
  final PaperKind kind;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = dark ? Colors.white.withValues(alpha: 0.06) : Pen.rule.withValues(alpha: 0.75)
      ..strokeWidth = 1;
    const step = 18.0;
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    if (kind == PaperKind.squared) {
      for (var x = step; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
      }
    } else {
      final m = Paint()
        ..color = Pen.margin
        ..strokeWidth = 1.4;
      canvas.drawLine(const Offset(30, 0), Offset(30, size.height), m);
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.kind != kind || old.dark != dark;
}

/// Výsledek zapsaný červenou tužkou a zakroužkovaný – jako u opravené písemky.
class RedPenScore extends StatelessWidget {
  const RedPenScore({super.key, required this.points, required this.max});
  final int points;
  final int max;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CirclePainter(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 18),
        child: Text('$points/$max', style: handwritten(size: 64)),
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Pen.red
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);
    final rx = size.width / 2, ry = size.height / 2;
    final path = Path();
    // ručně tažený ovál: o kousek víc než celá otáčka, mírně nepravidelný
    for (var i = 0; i <= 64; i++) {
      final t = -0.6 + i / 64 * (2 * pi + 0.5);
      final wobble = 1 + 0.035 * sin(t * 3) + i / 64 * 0.06;
      final pt = Offset(c.dx + cos(t) * rx * wobble, c.dy + sin(t) * ry * wobble * 0.96);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Červená fajfka / křížek jako od učitele.
class PenMark extends StatelessWidget {
  const PenMark({super.key, required this.ok, this.size = 26});
  final bool ok;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Text(ok ? '✓' : '✗', style: handwritten(size: size, color: ok ? Pen.ok : Pen.red));
}
