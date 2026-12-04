import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services/links.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'practice_screen.dart';
import 'print_dialog.dart';
import 'printers_screen.dart';
import '../services/topics.dart';
import 'subject_screen.dart';
import 'time_settings_dialog.dart';
import 'topic_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(kAppName),
        actions: [
          IconButton(
            tooltip: 'Čas navíc',
            icon: const Icon(Icons.timer_outlined),
            onPressed: () => showDialog(context: context, builder: (_) => const TimeSettingsDialog()),
          ),
          IconButton(
            tooltip: 'Tiskárny – Bluetooth, Wi-Fi, LAN',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrintersScreen())),
          ),
          IconButton(
            tooltip: 'Tisk tiskové fronty',
            icon: const Icon(Icons.print_outlined),
            onPressed: () => showPrintDialog(context),
          ),
          IconButton(
            tooltip: 'Sdílet odkaz na PC verzi e-mailem',
            icon: const Icon(Icons.share_outlined),
            onPressed: () async {
              final ok = await shareDownloadByEmail();
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Nenašel jsem e-mailovou aplikaci. Odkaz: $kDownloadPageUrl')),
                );
              }
            },
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth > 760;
        final blocks = [
          const _ExamBlock(exam: Exam.prijimacky, icon: Icons.school_outlined),
          const _ExamBlock(exam: Exam.maturita, icon: Icons.workspace_premium_outlined),
        ];
        return ListView(
          padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 16, vertical: 24),
          children: [
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: blocks[0]),
                const SizedBox(width: 16),
                Expanded(child: blocks[1]),
              ])
            else ...[blocks[0], const SizedBox(height: 16), blocks[1]],
            const SizedBox(height: 16),
            const _TestSearch(),
            const SizedBox(height: 16),
            const _WeakTopicsCard(),
            const SizedBox(height: 16),
            const _ChannelsCard(),
            const SizedBox(height: 16),
            const _TipsCard(),
          ],
        );
      }),
    );
  }
}

class _ExamBlock extends StatefulWidget {
  const _ExamBlock({required this.exam, required this.icon});
  final Exam exam;
  final IconData icon;

  @override
  State<_ExamBlock> createState() => _ExamBlockState();
}

class _ExamBlockState extends State<_ExamBlock> {
  Catalog? _catalog;

  @override
  void initState() {
    super.initState();
    Catalog.load().then((c) {
      if (mounted) setState(() => _catalog = c);
    });
  }

  /// Průměr nejlepších výsledků vypracovaných testů daného předmětu (ukázkový test se nepočítá).
  ({double percent, int count})? _average(Subject s) {
    final c = _catalog;
    if (c == null) return null;
    final bests = c
        .forSubject(widget.exam, s)
        .where((t) => t.year != 0)
        .map((t) => Store.I.best(t.id))
        .whereType<BestScore>()
        .toList();
    if (bests.isEmpty) return null;
    final avg = bests.map((b) => b.percent).reduce((a, b) => a + b) / bests.length;
    return (percent: avg, count: bests.length);
  }

  String _tests(int n) => n == 1 ? '1 test' : (n < 5 ? '$n testy' : '$n testů');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final exam = widget.exam;
    return PaperSheet(
      kind: PaperKind.lined, // přijímačky i maturita: linkovaný sešit
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(examLabel(exam), style: tt.displaySmall?.copyWith(color: cs.primary, height: 1.1)),
          const SizedBox(height: 4),
          Text(exam == Exam.prijimacky ? 'Jednotná přijímací zkouška na střední školy' : 'Didaktické testy společné části maturity',
              style: tt.bodyMedium),
          const SizedBox(height: 18),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final s in Subject.values) ...[
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SubjectButton(
                    subject: s,
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SubjectScreen(exam: exam, subject: s)),
                      );
                      if (mounted) setState(() {}); // obnoví průměr po návratu
                    },
                  ),
                  const SizedBox(height: 10),
                  Builder(builder: (context) {
                    final a = _average(s);
                    if (a == null) return Text('Průměr: zatím žádný test', style: tt.bodySmall);
                    return Row(children: [
                      Text('Průměr ', style: tt.bodySmall),
                      Text('${a.percent.round()} %', style: handwritten(size: 24, color: gradeRed(context))),
                      Text('  · ${_tests(a.count)}', style: tt.bodySmall),
                    ]);
                  }),
                ]),
              ),
              if (s == Subject.cestina) const SizedBox(width: 14),
            ],
          ]),
        ]),
    );
  }
}

/// Vyhledávání testů a řešení podle kódu testu (např. C9PAD25C0T01),
/// roku a názvu termínu.
class _TestSearch extends StatefulWidget {
  const _TestSearch();

  @override
  State<_TestSearch> createState() => _TestSearchState();
}

class _TestSearchState extends State<_TestSearch> {
  final _ctl = TextEditingController();
  Catalog? _catalog;
  String _q = '';

  @override
  void initState() {
    super.initState();
    Catalog.load().then((c) {
      if (mounted) setState(() => _catalog = c);
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim();
    final cat = _catalog;
    final hits = q.isEmpty || cat == null
        ? <TestEntry>[]
        : cat.tests.where((t) => t.matches(q, tagNames: cat.topicNames)).toList();
    final topicHits = q.isEmpty || cat == null ? <Topic>[] : cat.topics.where((t) => t.matches(q)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _ctl,
        onChanged: (v) => setState(() => _q = v),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: 'Hledat test: kód (C9PAD25C0T01), rok, termín, typ úlohy (nerovnice)…',
          border: const OutlineInputBorder(),
          suffixIcon: q.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Vymazat',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _ctl.clear();
                    _q = '';
                  }),
                ),
        ),
      ),
      // typové úlohy odpovídající hledání – videa a řešené úlohy (pro každou zkoušku zvlášť)
      if (topicHits.isNotEmpty)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: Column(children: [
            for (final t in topicHits.take(6))
              for (final e in Exam.values)
                if (cat!.tests.any((x) => x.exam == e && x.tags.contains(t.id)))
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.smart_display, color: Color(0xFFE62117)),
                  title: Text('Typová úloha: ${t.name}'),
                  subtitle: Text('${examLabel(e)} · ${subjectLabel(t.subject)} – videa a řešené úlohy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => TopicScreen(topic: t, exam: e, subject: t.subject)),
                  ),
                ),
          ]),
        ),
      if (q.isNotEmpty)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: hits.isEmpty
              ? const ListTile(leading: Icon(Icons.search_off), title: Text('Nic nenalezeno'))
              : Column(children: [
                  for (final t in hits.take(25))
                    ListTile(
                      dense: true,
                      leading: Icon(t.subject == Subject.matematika ? Icons.calculate_outlined : Icons.menu_book_outlined,
                          color: subjectHighlight(t.subject)),
                      title: Text('${examLabel(t.exam)} · ${subjectLabel(t.subject)} · ${t.yearLabel}'),
                      subtitle: Text([t.term, if (t.code != null) t.code!].join(' · ')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (solutionPdfUrl(t) != null)
                          IconButton(
                            tooltip: 'Řešení (PDF)',
                            icon: const Icon(Icons.picture_as_pdf_outlined),
                            onPressed: () => openExternal(solutionPdfUrl(t)!),
                          ),
                        IconButton(
                          tooltip: 'Procvičit',
                          icon: const Icon(Icons.play_arrow_rounded),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PracticeScreen(test: t))),
                        ),
                      ]),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PracticeScreen(test: t))),
                    ),
                  if (hits.length > 25)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text('… a dalších ${hits.length - 25} – upřesni hledání.'),
                    ),
                ]),
        ),
    ]);
  }
}

/// Přehled témat, která uživateli nejdou, seřazený podle dopadu na body.
class _WeakTopicsCard extends StatefulWidget {
  const _WeakTopicsCard();

  @override
  State<_WeakTopicsCard> createState() => _WeakTopicsCardState();
}

class _WeakTopicsCardState extends State<_WeakTopicsCard> {
  List<TopicStat>? _weak;
  bool _anyData = false;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    Store.I.resultsVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Store.I.resultsVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final all = await TopicStats.compute();
    if (!mounted) return;
    setState(() {
      _anyData = all.any((s) => s.hasData);
      _weak = all.where((s) => s.isWeak).toList()..sort((a, b) => b.impact.compareTo(a.impact));
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final weak = _weak;
    final shown = weak == null ? <TopicStat>[] : (_all ? weak : weak.take(6).toList());
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Expanded(child: Text('Co ti nejde – slabá témata', style: tt.titleMedium)),
              TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AllTopicsScreen())),
                child: const Text('Všechna témata'),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('Červené číslo = dopad na body: kolik bodů průměrně získáš v jednom testu navíc, '
                'když se daný typ úlohy naučíš.', style: tt.bodySmall),
          ),
          if (weak == null)
            const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator())
          else if (weak.isEmpty)
            ListTile(
              leading: Icon(_anyData ? Icons.emoji_events_outlined : Icons.info_outline),
              title: Text(_anyData
                  ? 'Žádné slabé téma – ve všech vyzkoušených typech úloh máš aspoň 60 %.'
                  : 'Zatím žádná data. Po vyhodnocení testu se tu objeví typy úloh, ve kterých ztrácíš nejvíc bodů.'),
            )
          else ...[
            for (final s in shown) TopicTile(stat: s, showExam: true),
            if (weak.length > 6)
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? 'Méně' : 'Zobrazit dalších ${weak.length - 6}'),
                ),
              ),
          ],
        ]),
      ),
    );
  }
}

class _ChannelsCard extends StatelessWidget {
  const _ChannelsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text('Edukativní kanály', style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final ch in kChannels)
          ListTile(
            leading: const Icon(Icons.smart_display_outlined, color: Colors.red),
            title: Text(ch.name),
            subtitle: Text(ch.about),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => openExternal(ch.url),
          ),
      ]),
    );
  }
}

class _TipsCard extends StatelessWidget {
  const _TipsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Důležité k testům', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final t in kExamTips)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('•  '),
                Expanded(child: Text(t)),
              ]),
            ),
        ]),
      ),
    );
  }
}
