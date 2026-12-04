// Typová úloha (téma): úspěšnost, dopad na body, videa a seznam úloh
// tohoto typu ve všech testech (s PDF řešením a spuštěním testu).
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/links.dart';
import '../services/storage.dart';
import '../services/topics.dart';
import '../theme.dart';
import 'practice_screen.dart';

class TopicScreen extends StatefulWidget {
  const TopicScreen({super.key, required this.topic, required this.exam, required this.subject});
  final Topic topic;
  final Exam exam;
  final Subject subject;

  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  TopicStat? _stat;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await TopicStats.one(widget.topic.id, widget.exam, widget.subject);
    if (!mounted) return;
    setState(() {
      _stat = s;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final s = _stat;
    return Scaffold(
      appBar: AppBar(title: Text(widget.topic.name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('${examLabel(widget.exam)} · ${subjectLabel(widget.subject)}', style: tt.titleSmall),
              const SizedBox(height: 8),
              if (s != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('V jednom testu průměrně ${fmtPoints(s.pointsPerTest)} z tohoto tématu '
                          '(${s.occurrences.length} ${s.occurrences.length == 1 ? 'test' : 'testů'} s touto úlohou).'),
                      const SizedBox(height: 6),
                      Text(s.hasData
                          ? 'Tvoje úspěšnost: ${(s.mastery * 100).round()} % (${s.earned}/${s.attempted} b.)'
                          : 'Zatím jsi žádnou úlohu tohoto typu nevyhodnotil(a).'),
                      const SizedBox(height: 6),
                      Row(children: [
                        const Text('Dopad na body: '),
                        Text('+${fmtPoints(s.impact)}', style: handwritten(size: 26, color: gradeRed(context))),
                        const Text(' / test'),
                      ]),
                      Text('= kolik bodů průměrně získáš navíc v jednom testu, když se tento typ úlohy naučíš.',
                          style: tt.bodySmall),
                    ]),
                  ),
                ),
              if (s != null && s.occurrences.isNotEmpty) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text('Procvičit jen tento typ úloh (${s.occurrences.length} '
                      '${s.occurrences.length == 1 ? 'test' : 'testů'})'),
                  onPressed: () => _drill(_ordered(s), 0),
                ),
              ],
              const SizedBox(height: 12),
              Text('Videa a vysvětlení', style: tt.titleMedium),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in topicVideoLinks(widget.topic, widget.exam))
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.smart_display, color: Color(0xFFE62117)),
                    label: Text(v.label),
                    onPressed: () => openExternal(v.url),
                  ),
              ]),
              const SizedBox(height: 16),
              Text('Řešené typové úlohy v testech', style: tt.titleMedium),
              Text('Řešení najdeš v PDF klíči (ikona PDF), šipkou procvičíš jen úlohy tohoto typu z daného testu.',
                  style: tt.bodySmall),
              if (s == null || s.occurrences.isEmpty) const ListTile(title: Text('Žádná úloha tohoto typu v katalogu.')),
              if (s != null)
                for (final o in s.occurrences) _occurrence(o),
            ]),
    );
  }

  /// Pořadí procvičování: nejdřív nevyzkoušené úlohy (od nejnovějšího testu),
  /// pak ty s nejnižší úspěšností.
  List<TestEntry> _ordered(TopicStat s) {
    double ratio(TopicOccurrence o) {
      final res = Store.I.taskResults(o.test.id);
      var e = 0, m = 0;
      for (final t in o.tasks) {
        final r = res[t.id];
        if (r == null) return -1; // nevyzkoušeno
        e += r.$1;
        m += r.$2;
      }
      return m == 0 ? -1 : e / m;
    }

    final list = [...s.occurrences];
    final r = {for (final o in list) o.test.id: ratio(o)};
    list.sort((a, b) {
      final c = r[a.test.id]!.compareTo(r[b.test.id]!);
      return c != 0 ? c : b.test.year.compareTo(a.test.year);
    });
    return list.map((o) => o.test).toList();
  }

  Future<void> _drill(List<TestEntry> tests, int start) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PracticeScreen(test: tests[start], topic: widget.topic, queue: tests.sublist(start + 1)),
      ),
    );
    if (mounted) _load(); // obnoví úspěšnost po procvičení
  }

  Widget _occurrence(TopicOccurrence o) {
    final res = Store.I.taskResults(o.test.id);
    final ids = o.tasks.map((t) {
      final r = res[t.id];
      return r == null ? t.id : '${t.id} (${r.$1}/${r.$2})';
    }).join(', ');
    final pdf = solutionPdfUrl(o.test);
    return Card(
      child: ListTile(
        title: Text('${o.test.yearLabel} · ${o.test.term}'),
        subtitle: Text('Úloha $ids · ${o.points} b.'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (pdf != null)
            IconButton(
              tooltip: 'Řešení (PDF)',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => openExternal(pdf),
            ),
          IconButton(
            tooltip: 'Procvičit úlohy tohoto typu z tohoto testu',
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: () {
              final all = _stat!.occurrences.map((x) => x.test).toList();
              _drill(all, all.indexOf(o.test));
            },
          ),
        ]),
      ),
    );
  }
}

/// Přehled všech témat (i bez vyplněných testů) seřazený podle dopadu na body.
class AllTopicsScreen extends StatelessWidget {
  const AllTopicsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Typové úlohy')),
      body: FutureBuilder<List<TopicStat>>(
        future: TopicStats.compute(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final all = snap.data!;
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final e in Exam.values)
              for (final sub in Subject.values) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
                  child: Text('${examLabel(e)} · ${subjectLabel(sub)}', style: Theme.of(context).textTheme.titleMedium),
                ),
                for (final s in (all.where((x) => x.exam == e && x.subject == sub).toList()
                  ..sort((a, b) => b.impact.compareTo(a.impact))))
                  TopicTile(stat: s),
              ],
          ]);
        },
      ),
    );
  }
}

/// Řádek tématu: název, úspěšnost, dopad na body, video a detail.
class TopicTile extends StatelessWidget {
  const TopicTile({super.key, required this.stat, this.showExam = false});
  final TopicStat stat;
  final bool showExam;

  @override
  Widget build(BuildContext context) {
    final s = stat;
    final info = [
      if (showExam) '${examLabel(s.exam)} · ${subjectLabel(s.subject)}',
      s.hasData ? 'úspěšnost ${(s.mastery * 100).round()} % (${s.earned}/${s.attempted} b.)' : 'zatím nevyzkoušeno',
    ].join(' · ');
    void open() => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TopicScreen(topic: s.topic, exam: s.exam, subject: s.subject)),
        );
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Icon(s.subject == Subject.matematika ? Icons.calculate_outlined : Icons.menu_book_outlined,
          color: subjectHighlight(s.subject)),
      title: Text(s.topic.name),
      subtitle: Text(info),
      // klik na řádek otevře detail – tam jsou videa, řešené úlohy a procvičování
      onTap: open,
      trailing: Tooltip(
        message: 'Dopad na body: o kolik bodů si průměrně v testu polepšíš, když téma zvládneš',
        child: Text('+${fmtPoints(s.impact)}', style: handwritten(size: 22, color: gradeRed(context))),
      ),
    );
  }
}
