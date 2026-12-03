// Vyhodnocení: body u každé úlohy, chyby červeně s křížkem, uložení
// nejlepšího skóre, videořešení celého testu, PDF s řešením a protokol k tisku.
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models.dart';
import '../services/grading.dart';
import '../services/links.dart';
import '../services/pdf_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/paper.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.test,
    required this.content,
    required this.answers,
    this.timeUp = false,
  });
  final TestEntry test;
  final TestContent content;
  final Map<String, String> answers;
  final bool timeUp;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final Map<String, int> _manual = {};
  bool _record = false;
  BestScore? _prevBest;

  GradeReport get _report => gradeAll(widget.content, widget.answers, _manual);

  @override
  void initState() {
    super.initState();
    _prevBest = Store.I.best(widget.test.id);
    _save();
  }

  Future<void> _save() async {
    final r = _report;
    final rec = await Store.I.submitScore(widget.test.id, r.points, r.maxPoints);
    if (mounted && rec) setState(() => _record = true);
  }

  String _userAnswer(TaskDef t) {
    switch (t.type) {
      case TaskType.yesno:
      case TaskType.match:
      case TaskType.numbers:
        return t.items.map((i) => '${i.id}: ${(widget.answers[i.id] ?? '').isEmpty ? '–' : widget.answers[i.id]}').join(', ');
      case TaskType.manual:
        return 'řešeno na papír';
      default:
        final a = widget.answers[t.id] ?? '';
        return a.trim().isEmpty ? '–' : a;
    }
  }

  pw.Widget _cell(String s, {bool red = false, bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.all(4),
        child: pw.Text(s,
            style: pw.TextStyle(
              fontSize: 9,
              color: red ? PdfColors.red : PdfColors.black,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            )),
      );

  Future<void> _protocolPdf() async {
    final r = _report;
    final theme = await PdfService.theme();
    final doc = pw.Document(theme: theme);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (_) => [
        pw.Text('Vyhodnocení testu', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.Text(widget.test.title),
        pw.SizedBox(height: 6),
        pw.Text('Výsledek: ${r.points} / ${r.maxPoints} bodů (${r.percent.toStringAsFixed(0)} %)',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 12),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: const {
            0: pw.FixedColumnWidth(55),
            1: pw.FixedColumnWidth(55),
            2: pw.FlexColumnWidth(3),
            3: pw.FlexColumnWidth(3),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [for (final h in ['Úloha', 'Body', 'Tvoje odpověď', 'Správně']) _cell(h, bold: true)],
            ),
            for (final x in r.results)
              pw.TableRow(
                decoration: x.fullyCorrect || x.needsManual ? null : const pw.BoxDecoration(color: PdfColor(1, 0.92, 0.92)),
                children: [
                  _cell('${x.task.id}${x.fullyCorrect || x.needsManual ? '' : '  X'}', red: !x.fullyCorrect && !x.needsManual, bold: true),
                  _cell('${x.points}/${x.task.points}', red: !x.fullyCorrect && !x.needsManual, bold: true),
                  _cell(_userAnswer(x.task), red: !x.fullyCorrect && !x.needsManual),
                  _cell(correctAnswerText(x.task)),
                ],
              ),
          ],
        ),
      ],
    ));
    final bytes = await doc.save();
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: 'Vyhodnoceni_${widget.test.id}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vyhodnocení'),
        actions: [
          IconButton(tooltip: 'Vytisknout protokol', icon: const Icon(Icons.print_outlined), onPressed: _protocolPdf),
          // vpravo nahoře: videořešení celého testu (každý kanál zvlášť) + PDF s řešením
          if (widget.test.videos.isEmpty)
            IconButton(
              tooltip: 'Hledat videořešení testu na YouTube',
              icon: const Icon(Icons.smart_display_outlined),
              onPressed: () => openExternal(videoSearchUrl(widget.test)),
            ),
          for (final (i, v) in widget.test.videos.indexed)
            IconButton(
              tooltip: 'Videořešení celého testu – ${v.channel}${widget.test.videos.length > 1 ? ' (${i + 1})' : ''}',
              icon: const Icon(Icons.smart_display, color: Color(0xFFE62117)),
              onPressed: () => openExternal(v.url),
            ),
          if (solutionPdfUrl(widget.test) != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                tooltip: widget.test.pdfKey != null ? 'Řešení (klíč) v PDF' : 'Řešení testu',
                icon: const Icon(Icons.picture_as_pdf, color: Color(0xFFC8302B)),
                onPressed: () => openExternal(solutionPdfUrl(widget.test)!),
              ),
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        PaperSheet(
          kind: PaperKind.lined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (widget.timeUp) const Text('Čas vypršel – test byl vyhodnocen automaticky.'),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, children: [
                RedPenScore(points: r.points, max: r.maxPoints),
                Text('${r.percent.toStringAsFixed(0)} %', style: handwritten(size: 44, color: gradeRed(context))),
              ]),
              const SizedBox(height: 8),
              Text(widget.test.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(_record
                  ? 'Nový osobní rekord – uloženo.'
                  : (_prevBest != null ? 'Nejlepší skóre: ${_prevBest!.points}/${_prevBest!.maxPoints} b.' : '')),
              if (r.results.any((x) => x.needsManual))
                const Text('U úloh označených tužkou si přiděl body podle klíče – skóre se uloží automaticky.'),
            ]),
        ),
        const SizedBox(height: 12),
        for (final x in r.results) _row(x, cs),
      ]),
    );
  }

  Widget _row(TaskResult x, ColorScheme cs) {
    final t = x.task;
    final ok = x.fullyCorrect;
    final red = gradeRed(context);
    final color = x.needsManual ? cs.onSurface : (ok ? gradeOk(context) : red);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        // body „na okraji“ červenou tužkou, jako u opravené písemky
        child: MarginRow(
          margin: Text('${x.points}/${t.points}', style: handwritten(size: 24, color: color)),
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(
              width: 30,
              child: x.needsManual ? const Icon(Icons.edit_outlined) : PenMark(ok: ok),
            ),
            Text('Úloha ${t.id}', style: Theme.of(context).textTheme.titleMedium),
          ]),
          if (!x.needsManual) ...[
            Text('Tvoje odpověď: ${_userAnswer(t)}',
                style: TextStyle(
                  color: ok ? null : red,
                  decoration: ok ? null : TextDecoration.lineThrough,
                  decorationColor: red,
                  decorationThickness: 2,
                )),
            Text('Správně: ${correctAnswerText(t)}', style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
          if (x.needsManual)
            Row(children: [
              const Text('Moje body: '),
              DropdownButton<int>(
                value: _manual[t.id] ?? 0,
                items: [for (var p = 0; p <= t.points; p++) DropdownMenuItem(value: p, child: Text('$p'))],
                onChanged: (v) {
                  setState(() => _manual[t.id] = v ?? 0);
                  _save();
                },
              ),
            ]),
          if (t.solution.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Postup: ${t.solution}', style: Theme.of(context).textTheme.bodySmall),
          ),
            ]),
          ),
        ),
      ),
    );
  }
}
