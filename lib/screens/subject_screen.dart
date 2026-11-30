import 'package:flutter/material.dart';

import '../models.dart';
import '../services/storage.dart';
import 'practice_screen.dart';

class SubjectScreen extends StatefulWidget {
  const SubjectScreen({super.key, required this.exam, required this.subject});
  final Exam exam;
  final Subject subject;

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  late Future<Catalog> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = Catalog.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${examLabel(widget.exam)} · ${subjectLabel(widget.subject)}')),
      body: FutureBuilder<Catalog>(
        future: _catalog,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final tests = snap.data!.forSubject(widget.exam, widget.subject);
          if (tests.isEmpty) {
            return const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Pro tento předmět zatím nejsou v katalogu žádné testy.\n'
                  'Doplníš je nástrojem tools/crawl_catalog.py (viz README).', textAlign: TextAlign.center),
            ));
          }
          final years = tests.map((t) => t.year).toSet().toList()
            ..sort((a, b) => a == 0 ? -1 : (b == 0 ? 1 : b.compareTo(a)));
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final y in years) _YearTile(
                year: y,
                tests: tests.where((t) => t.year == y).toList(),
                onChanged: () => setState(() {}),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _YearTile extends StatelessWidget {
  const _YearTile({required this.year, required this.tests, required this.onChanged});
  final int year;
  final List<TestEntry> tests;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final bests = tests.map((t) => Store.I.best(t.id)).whereType<BestScore>().toList();
    return Card(
      child: ExpansionTile(
        leading: CircleAvatar(child: Text(year == 0 ? '★' : "'${(year % 100).toString().padLeft(2, '0')}")),
        title: Text(year == 0 ? 'Ukázkový test' : 'Rok $year', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(bests.isEmpty
            ? '${tests.length} ${tests.length == 1 ? 'termín' : 'termíny'}'
            : 'Vypracováno ${bests.length}/${tests.length} · nejlepší ${bests.map((b) => b.percent).reduce((a, b) => a > b ? a : b).round()} %'),
        children: [for (final t in tests) _TermRow(test: t, onChanged: onChanged)],
      ),
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.test, required this.onChanged});
  final TestEntry test;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final best = Store.I.best(test.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(test.term, style: Theme.of(context).textTheme.titleSmall)),
          if (best != null) ...[
            Chip(
              avatar: const Icon(Icons.emoji_events_outlined, size: 18),
              label: Text('${best.points}/${best.maxPoints} b. (${best.percent.round()} %)'),
            ),
            IconButton(
              tooltip: 'Vynulovat nejlepší skóre (jen v tomto zařízení)',
              icon: const Icon(Icons.restart_alt),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Vynulovat skóre?'),
                    content: Text('Smaže se uložené nejlepší skóre testu „${test.term}“ v tomto zařízení.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Zrušit')),
                      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Vynulovat')),
                    ],
                  ),
                );
                if (ok == true) {
                  await Store.I.resetScore(test.id);
                  onChanged();
                }
              },
            ),
          ],
        ]),
        Text('${test.durationMin} min · max. ${test.maxPoints} b.', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow),
            label: const Text('Procvičit'),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => PracticeScreen(test: test)));
              onChanged();
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.playlist_add),
            label: const Text('Přidat do tiskové fronty'),
            onPressed: test.pdfTest == null
                ? null
                : () async {
                    final added = await Store.I.addToQueue(test.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(added ? 'Přidáno do tiskové fronty.' : 'Test už ve frontě je.'),
                      ));
                    }
                  },
          ),
        ]),
      ]),
    );
  }
}
