// Vyhodnocení: body u každé úlohy, chyby červeně s křížkem, uložení
// nejlepšího skóre a bodů po úlohách (slabá témata), videořešení celého testu,
// PDF s řešením a u každé úlohy odkaz na její typovou úlohu (téma).
import 'package:flutter/material.dart';

import '../models.dart';
import 'practice_screen.dart';
import 'topic_screen.dart';
import '../services/grading.dart';
import '../services/links.dart';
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
    this.topic,
    this.queue = const [],
  });
  final TestEntry test;
  final TestContent content;
  final Map<String, String> answers;
  final bool timeUp;

  /// Procvičování jednoho typu úlohy: [content] obsahuje jen tyto úlohy.
  final Topic? topic;
  final List<TestEntry> queue;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final Map<String, int> _manual = {};
  bool _record = false;
  BestScore? _prevBest;
  Catalog? _catalog;

  GradeReport get _report => gradeAll(widget.content, widget.answers, _manual);

  @override
  void initState() {
    super.initState();
    _prevBest = Store.I.best(widget.test.id);
    Catalog.load().then((c) {
      if (mounted) setState(() => _catalog = c);
    });
    _save();
  }

  Future<void> _save() async {
    final r = _report;
    // body po úlohách z tohoto pokusu – ručně hodnocené úlohy jen když si je uživatel ohodnotil
    final now = {
      for (final x in r.results)
        if (!x.needsManual || _manual.containsKey(x.task.id)) x.task.id: (x.points, x.task.points),
    };
    if (widget.topic != null) {
      // jen část testu: přepíše body těchto úloh, ostatní a nejlepší skóre testu zůstávají
      await Store.I.saveTaskResults(widget.test.id, {...Store.I.taskResults(widget.test.id), ...now});
      return;
    }
    await Store.I.saveTaskResults(widget.test.id, now);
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

  @override
  Widget build(BuildContext context) {
    final r = _report;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vyhodnocení'),
        actions: [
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
              if (widget.topic != null)
                Text('Typová úloha: ${widget.topic!.name}', style: Theme.of(context).textTheme.titleMedium),
              Text(widget.test.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              if (widget.topic == null)
              Text(_record
                  ? 'Nový osobní rekord – uloženo.'
                  : (_prevBest != null ? 'Nejlepší skóre: ${_prevBest!.points}/${_prevBest!.maxPoints} b.' : '')),
              if (r.results.any((x) => x.needsManual))
                const Text('U úloh označených tužkou si přiděl body podle klíče – skóre se uloží automaticky.'),
            ]),
        ),
        const SizedBox(height: 12),
        for (final x in r.results) _row(x, cs),
        if (widget.topic != null) ...[
          const SizedBox(height: 8),
          if (widget.queue.isNotEmpty)
            FilledButton.icon(
              icon: const Icon(Icons.skip_next_rounded),
              label: Text('Další úloha tohoto typu – ${widget.queue.first.yearLabel} · ${widget.queue.first.term}'),
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => PracticeScreen(test: widget.queue.first, topic: widget.topic, queue: widget.queue.sublist(1)),
                ),
              ),
            )
          else
            const ListTile(leading: Icon(Icons.emoji_events_outlined), title: Text('Prošel(a) jsi všechny úlohy tohoto typu.')),
        ],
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
          if (t.tags.isNotEmpty && _catalog != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                for (final tag in t.tags)
                  if (_catalog!.topic(tag) case final topic?)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.smart_display_outlined, size: 18),
                      label: Text(topic.name),
                      tooltip: 'Typová úloha – videa a další úlohy tohoto typu',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TopicScreen(topic: topic, exam: widget.test.exam, subject: widget.test.subject),
                        ),
                      ),
                    ),
              ]),
            ),
            ]),
          ),
        ),
      ),
    );
  }
}
