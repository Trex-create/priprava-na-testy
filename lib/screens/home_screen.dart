import 'dart:io';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services/links.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'camera_screen.dart';
import 'print_dialog.dart';
import 'printers_screen.dart';
import 'subject_screen.dart';
import 'time_settings_dialog.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isMobile = Platform.isAndroid;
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
            icon: const Icon(Icons.settings_bluetooth),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrintersScreen())),
          ),
          IconButton(
            tooltip: 'Tisk tiskové fronty',
            icon: const Icon(Icons.print_outlined),
            onPressed: () => showPrintDialog(context),
          ),
          if (isMobile)
            IconButton(
              tooltip: 'Vyfotit záznamový arch',
              icon: const Icon(Icons.photo_camera_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CameraScreen())),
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
