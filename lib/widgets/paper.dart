// Prvky „Sešitu 2.0“: papír (čtverečkovaný / linkovaný, v tmavém režimu tabule),
// číslice v políčkách archu, tlačítko předmětu se zvýrazňovačem, body na okraji
// a hodnocení červenou tužkou.
import 'dart:math';

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

enum PaperKind { squared, lined }

class PaperSheet extends StatelessWidget {
  const PaperSheet({super.key, required this.kind, required this.child, this.padding = const EdgeInsets.all(20)});
  final PaperKind kind;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? Pen.boardCard : Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: dark ? Border.all(color: Pen.chalk.withValues(alpha: 0.15)) : null,
        boxShadow: dark
            ? null
            : const [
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
      ..color = dark ? Pen.chalk.withValues(alpha: 0.07) : Pen.rule.withValues(alpha: 0.75)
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
        ..color = dark ? Pen.chalkPink.withValues(alpha: 0.6) : Pen.margin
        ..strokeWidth = 1.4;
      canvas.drawLine(const Offset(30, 0), Offset(30, size.height), m);
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.kind != kind || old.dark != dark;
}

/// Číslice v políčkách jako na záznamovém archu (časomíra, body).
class BoxedDigits extends StatelessWidget {
  const BoxedDigits(this.text, {super.key, this.size = 16, this.highlight = false});
  final String text;
  final double size;
  final bool highlight; // žlutý zvýrazňovač (dochází čas)

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = dark ? Pen.chalk : Pen.blue;
    final fill = highlight ? (dark ? Pen.chalkYellow : Pen.marker) : (dark ? Colors.transparent : Colors.white);
    final fg = highlight && dark ? Pen.board : ink;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final ch in text.split(''))
        if (ch == ':')
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(':', style: archDigits(size: size, color: ink)),
          )
        else
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 1),
            width: size * 0.95,
            height: size * 1.35,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: fill, border: Border.all(color: ink, width: 1.4)),
            child: Text(ch, style: archDigits(size: size, color: fg)),
          ),
    ]);
  }
}

/// Styl rámečku tlačítka předmětu (návrhy A–D na stránce s koncepty).
enum FrameStyle { outlined, filled, offsetShadow, sideTab }

/// Zvolený styl rámečku – změnou této konstanty se přepne celá aplikace.
const FrameStyle kFrameStyle = FrameStyle.offsetShadow; // zvolená varianta C

/// Tlačítko předmětu se zvýrazňovačem (čeština modrá, matematika růžová).
class SubjectButton extends StatelessWidget {
  const SubjectButton({super.key, required this.subject, required this.onPressed, this.style = kFrameStyle});
  final Subject subject;
  final VoidCallback onPressed;
  final FrameStyle style;

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final hl = subjectHighlight(subject);
    final ink = dark ? Pen.chalk : Pen.blue;
    final base = dark ? Colors.transparent : Colors.white;
    final radius = BorderRadius.circular(6);

    BoxDecoration deco;
    switch (style) {
      case FrameStyle.outlined:
        deco = BoxDecoration(color: base, borderRadius: radius, border: Border.all(color: hl, width: 4));
      case FrameStyle.filled:
        deco = BoxDecoration(
          color: Color.alphaBlend(hl.withValues(alpha: dark ? 0.35 : 0.45), dark ? Pen.boardCard : Colors.white),
          borderRadius: radius,
          border: Border.all(color: ink, width: 1.5),
        );
      case FrameStyle.offsetShadow:
        deco = BoxDecoration(
          color: dark ? Pen.boardCard : Colors.white,
          borderRadius: radius,
          border: Border.all(color: ink, width: 1.5),
          boxShadow: [BoxShadow(color: hl, offset: const Offset(5, 5))],
        );
      case FrameStyle.sideTab:
        deco = BoxDecoration(
          color: base,
          borderRadius: radius,
          border: Border(
            left: BorderSide(color: hl, width: 12),
            top: BorderSide(color: ink, width: 1.5),
            right: BorderSide(color: ink, width: 1.5),
            bottom: BorderSide(color: ink, width: 1.5),
          ),
        );
    }

    // dekorace (vč. posunutého stínu) mimo Material, jinak by ji ink vrstva ořízla
    return DecoratedBox(
      decoration: deco,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: style == FrameStyle.sideTab ? MainAxisAlignment.start : MainAxisAlignment.center,
              children: [
                if (style == FrameStyle.sideTab) const SizedBox(width: 12),
                Icon(subject == Subject.cestina ? Icons.menu_book_outlined : Icons.calculate_outlined, color: ink, size: 20),
                const SizedBox(width: 8),
                Text(subjectLabel(subject), style: Theme.of(context).textTheme.titleMedium?.copyWith(color: ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Řádek s okrajem sešitu: vlevo „na okraji“ body červenou tužkou.
class MarginRow extends StatelessWidget {
  const MarginRow({super.key, required this.margin, required this.child});
  final Widget margin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final line = isDark(context) ? Pen.chalkPink.withValues(alpha: 0.6) : Pen.margin;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(width: 52, child: Align(alignment: const Alignment(0, -0.6), child: margin)),
        Container(width: 1.5, color: line),
        const SizedBox(width: 10),
        Expanded(child: child),
      ]),
    );
  }
}

/// Výsledek zapsaný červenou tužkou a zakroužkovaný – jako u opravené písemky.
class RedPenScore extends StatelessWidget {
  const RedPenScore({super.key, required this.points, required this.max});
  final int points;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = gradeRed(context);
    return CustomPaint(
      painter: _CirclePainter(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 18),
        child: Text('$points/$max', style: handwritten(size: 64, color: c)),
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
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
  bool shouldRepaint(_CirclePainter old) => old.color != color;
}

/// Fajfka / křížek jako od učitele.
class PenMark extends StatelessWidget {
  const PenMark({super.key, required this.ok, this.size = 26});
  final bool ok;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Text(ok ? '✓' : '✗', style: handwritten(size: size, color: ok ? gradeOk(context) : gradeRed(context)));
}
