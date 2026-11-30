// Režim „Procvičit“: interaktivní test, časomíra (+ čas navíc), závěrečný
// odpočet, hudba, potlačení oznámení a kontrola opuštění aplikace.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services/links.dart';
import '../services/music.dart';
import '../services/pdf_service.dart';
import '../services/storage.dart';
import '../services/system.dart';
import '../theme.dart';
import '../widgets/answer_input.dart';
import '../widgets/cheat_quiz_dialog.dart';
import 'result_screen.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, required this.test});
  final TestEntry test;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> with WidgetsBindingObserver {
  TestContent? _content;
  bool _contentLoaded = false;
  String? _pdfError;
  final List<Uint8List> _pages = [];
  final Map<String, String> _answers = {};
  final TextEditingController _notes = TextEditingController();
  int _current = 0;

  late Duration _remaining;
  Timer? _ticker;
  bool _started = false;
  bool _paused = false;
  bool _finished = false;

  Timer? _awayTimer;
  bool _cheatPending = false;
  bool _quizOpen = false;
  bool _dndOn = false;

  TestEntry get test => widget.test;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _remaining = Duration(minutes: test.durationMin + Store.I.extraMinutes);
    _load();
  }

  Future<void> _load() async {
    _content = await Catalog.loadContent(test);
    if (!mounted) return;
    setState(() => _contentLoaded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showStartDialog());
    _loadPdf();
  }

  Future<void> _loadPdf() async {
    if (test.pdfTest == null) return;
    setState(() {
      _pdfError = null;
      _pages.clear();
    });
    try {
      final pdf = await PdfService.fetch(test.pdfTest!);
      await for (final png in PdfService.pages(pdf)) {
        if (!mounted) return;
        setState(() => _pages.add(png));
      }
    } catch (e) {
      if (mounted) setState(() => _pdfError = 'Zadání se nepodařilo načíst: $e');
    }
  }

  // ---------------------------------------------------------------- start

  Future<void> _showStartDialog() async {
    final total = test.durationMin + Store.I.extraMinutes;
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: Text(test.term),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Časový limit: ${test.durationMin} min'
              '${Store.I.extraMinutes > 0 ? ' + ${Store.I.extraMinutes} min navíc = $total min' : ''}'),
          const SizedBox(height: 6),
          Text('Hudba: ${MusicService.label(Store.I.music)}'),
          const SizedBox(height: 6),
          const Text('Během testu se potlačí oznámení. Když aplikaci opustíš na déle než 30 s, '
              'test se pozastaví.'),
          if (_content == null) ...[
            const SizedBox(height: 10),
            const Text('Klíč tohoto testu zatím není v aplikaci – po vyhodnocení si body sečteš podle oficiálního klíče.',
                style: TextStyle(fontStyle: FontStyle.italic)),
          ],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Zpět')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Začít test')),
        ],
      ),
    );
    if (go != true) {
      if (mounted) Navigator.pop(context);
      return;
    }
    await _prepareSystem();
    if (await MusicService.openYoutubeIfChosen() && mounted) {
      // YouTube hraje mimo aplikaci – časomíra se spustí až po návratu.
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          title: const Text('Hudba'),
          content: const Text('Hudba se otevřela v YouTube. Až bude hrát, vrať se sem a spusť časomíru.\n'
              'Na Androidu hraje YouTube na pozadí jen s Premium; jinak zvol v nastavení časomíry vlastní audio soubor.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Spustit časomíru'))],
        ),
      );
    }
    _begin();
  }

  Future<void> _prepareSystem() async {
    if (!SystemBridge.isAndroid) return;
    await SystemBridge.ensureNotificationPermission();
    var access = await SystemBridge.hasDndAccess();
    if (!access && !Store.I.dndAsked && mounted) {
      await Store.I.setDndAsked();
      if (!mounted) return;
      final open = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Potlačení oznámení'),
          content: const Text('Aby během testu nevyskakovala oznámení (ani zvuk a vibrace), povol aplikaci '
              'přístup k režimu Nerušit. Otevřu nastavení – stačí jednou.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Teď ne')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Otevřít nastavení')),
          ],
        ),
      );
      if (open == true) await SystemBridge.requestDndAccess();
      access = await SystemBridge.hasDndAccess();
    }
    if (access) {
      await SystemBridge.setDnd(true);
      _dndOn = true;
    }
  }

  /// Původní délka testu (vč. času navíc) – od ní se počítá pozice hudby.
  late Duration _testTotal;
  Duration get _elapsed => _testTotal - _remaining;

  void _begin() {
    if (!mounted) return;
    _testTotal = _remaining;
    setState(() => _started = true);
    MusicService.startWithTest(); // zvuk startuje současně s časomírou
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (_paused || _finished || !mounted) return;
    setState(() => _remaining -= const Duration(seconds: 1));
    if (_remaining <= Duration.zero) {
      _remaining = Duration.zero;
      _evaluate(auto: true);
    }
  }

  void _adjust(int minutes) {
    setState(() {
      _remaining += Duration(minutes: minutes);
      if (_remaining < const Duration(seconds: 10)) _remaining = const Duration(seconds: 10);
    });
    MusicService.syncTo(_elapsed); // +5 min na časomíře = zvuk o 5 min zpět
  }

  // ---------------------------------------------------------- anti-cheat

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_started || _finished) return;
    if (state == AppLifecycleState.resumed) {
      _awayTimer?.cancel();
      _awayTimer = null;
      if (_cheatPending && !_quizOpen) _showCheatQuiz();
    } else if (_awayTimer == null && !_cheatPending) {
      _awayTimer = Timer(kAwayLimit, _onAwayTooLong);
    }
  }

  Future<void> _onAwayTooLong() async {
    _awayTimer = null;
    if (_finished || !mounted) return;
    setState(() {
      _paused = true;
      _cheatPending = true;
    });
    await MusicService.pause();
    if (_dndOn) {
      await SystemBridge.setDnd(false); // jinak by se naše upozornění neukázalo
      _dndOn = false;
    }
    await SystemBridge.notify('Jestlipak nám tu někdo nepodvádí',
        'Test „${test.term}“ je pozastavený. Vrať se do aplikace a pokračuj.');
  }

  Future<void> _showCheatQuiz() async {
    _quizOpen = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const CheatQuizDialog(),
    );
    _quizOpen = false;
    if (!mounted) return;
    setState(() {
      _cheatPending = false;
      _paused = false;
    });
    if (await SystemBridge.hasDndAccess()) {
      await SystemBridge.setDnd(true);
      _dndOn = true;
    }
    await MusicService.syncTo(_elapsed);
    await MusicService.resume();
  }

  // --------------------------------------------------------- vyhodnocení

  Future<void> _cleanup() async {
    _ticker?.cancel();
    _awayTimer?.cancel();
    if (_dndOn) {
      _dndOn = false;
      await SystemBridge.setDnd(false);
    }
    await MusicService.stop();
  }

  Future<void> _evaluate({bool auto = false}) async {
    if (_finished) return;
    if (!auto) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Vyhodnotit test?'),
          content: Text(_unanswered > 0 ? 'Nevyplněných úloh: $_unanswered. Chceš přesto vyhodnotit?' : 'Test se ukončí a vyhodnotí.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Pokračovat v testu')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Vyhodnotit')),
          ],
        ),
      );
      if (ok != true || _finished) return;
    }
    setState(() => _finished = true);
    await _cleanup();
    if (!mounted) return;
    if (_content != null) {
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ResultScreen(test: test, content: _content!, answers: _answers, timeUp: auto)),
      );
    } else {
      await _selfEvaluate(auto);
    }
  }

  /// Záložní hodnocení pro testy, jejichž klíč ještě není v datech aplikace.
  Future<void> _selfEvaluate(bool timeUp) async {
    final ctl = TextEditingController();
    final pts = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: Text(timeUp ? 'Čas vypršel – vyhodnocení' : 'Vyhodnocení'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Otevři oficiální klíč, porovnej odpovědi a zapiš získané body.'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            if (test.pdfKey != null)
              OutlinedButton.icon(icon: const Icon(Icons.key), label: const Text('Klíč (PDF)'),
                  onPressed: () => openExternal(test.pdfKey!)),
            if (test.solutionPage != null)
              OutlinedButton.icon(icon: const Icon(Icons.public), label: const Text('Řešení na webu'),
                  onPressed: () => openExternal(test.solutionPage!)),
            OutlinedButton.icon(icon: const Icon(Icons.smart_display_outlined), label: const Text('Videorozbor'),
                onPressed: () => openExternal(videoUrlFor(test, null, null))),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: ctl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Získané body (0–${test.maxPoints})', border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, null), child: const Text('Neukládat')),
          FilledButton(
            onPressed: () => Navigator.pop(c, int.tryParse(ctl.text.trim())),
            child: const Text('Uložit skóre'),
          ),
        ],
      ),
    );
    if (pts != null) {
      final rec = await Store.I.submitScore(test.id, pts.clamp(0, test.maxPoints), test.maxPoints);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(rec ? 'Nový osobní rekord: $pts b.' : 'Uloženo. Nejlepší skóre zůstává.'),
        ));
      }
    }
    if (mounted) Navigator.pop(context);
  }

  int get _unanswered => _content == null ? 0 : _content!.tasks.where((t) => !_isAnswered(t)).length;

  bool _isAnswered(TaskDef t) {
    switch (t.type) {
      case TaskType.yesno:
      case TaskType.match:
        return t.items.every((i) => (_answers[i.id] ?? '').isNotEmpty);
      case TaskType.manual:
        return true;
      default:
        return (_answers[t.id] ?? '').trim().isNotEmpty;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cleanup();
    _notes.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------- UI

  String _fmt(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    final mm = m.toString().padLeft(2, '0'), ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ukončit test bez vyhodnocení?'),
        content: const Text('Odpovědi se neuloží.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Zůstat')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ukončit')),
        ],
      ),
    );
    if (leave == true && mounted) {
      _finished = true;
      await _cleanup();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final low = _remaining.inMinutes < 5;
    final finalCountdown = _started && !_finished && _remaining.inSeconds <= kFinalCountdownSec;

    final body = !_contentLoaded
        ? const Center(child: CircularProgressIndicator())
        : LayoutBuilder(builder: (context, c) {
            final panel = _answerPanel();
            if (test.pdfTest == null) return panel;
            if (c.maxWidth > 900) {
              return Row(children: [
                Expanded(child: _pdfView()),
                const VerticalDivider(width: 1),
                SizedBox(width: 460, child: panel),
              ]);
            }
            return DefaultTabController(
              length: 2,
              child: Column(children: [
                const TabBar(tabs: [Tab(text: 'Zadání'), Tab(text: 'Odpovědi')]),
                Expanded(child: TabBarView(children: [_pdfView(), panel])),
              ]),
            );
          });

    return PopScope(
      canPop: !_started || _finished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('${test.yearLabel} · ${test.term}', overflow: TextOverflow.ellipsis),
          actions: [
            if (_started)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Chip(
                  backgroundColor: low ? Pen.marker : null, // zvýrazňovač, když dochází čas
                  avatar: Icon(_paused ? Icons.pause : Icons.timer, size: 18, color: low ? cs.error : null),
                  label: Text(_fmt(_remaining),
                      style: TextStyle(fontFeatures: const [FontFeature.tabularFigures()], color: low ? cs.error : null,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            if (_started && !_finished)
              PopupMenuButton<int>(
                tooltip: 'Upravit čas',
                icon: const Icon(Icons.more_time),
                onSelected: _adjust,
                itemBuilder: (_) => [
                  for (final m in [5, 10, 15, 20, 30]) PopupMenuItem(value: m, child: Text('+ $m min')),
                  for (final m in [-5, -10]) PopupMenuItem(value: m, child: Text('− ${-m} min')),
                ],
              ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                onPressed: _started && !_finished ? () => _evaluate() : null,
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Vyhodnotit'),
              ),
            ),
          ],
        ),
        body: Stack(children: [
          Positioned.fill(child: body),
          if (_cheatPending)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.visibility, size: 48),
                        const SizedBox(height: 8),
                        const Text('Jestlipak nám tu někdo nepodvádí', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _quizOpen ? null : _showCheatQuiz, child: const Text('Pokračovat')),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          if (finalCountdown)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Text('${_remaining.inSeconds}',
                      style: TextStyle(fontSize: 160, fontWeight: FontWeight.w900, color: cs.error.withValues(alpha: 0.55))),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _pdfView() {
    if (_pdfError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_pdfError!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: _loadPdf, icon: const Icon(Icons.refresh), label: const Text('Zkusit znovu')),
          ]),
        ),
      );
    }
    if (_pages.isEmpty) return const Center(child: CircularProgressIndicator());
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _pages.length,
      itemBuilder: (_, i) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InteractiveViewer(
          maxScale: 4,
          child: DecoratedBox(
            decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(blurRadius: 2, color: Colors.black26)]),
            child: Image.memory(_pages[i], fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  Widget _answerPanel() {
    final c = _content;
    if (c == null) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        const Card(
          child: ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Klíč k testu zatím není v aplikaci'),
            subtitle: Text('Řeš podle zadání, odpovědi si zapisuj sem nebo na papír. '
                'Po vyhodnocení otevřeš oficiální klíč a zapíšeš body. '
                'Klíč lze doplnit nástrojem tools/import_key.py.'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          maxLines: 18,
          decoration: const InputDecoration(labelText: 'Poznámky / odpovědi', border: OutlineInputBorder()),
        ),
      ]);
    }
    final t = c.tasks[_current];
    return ListView(padding: const EdgeInsets.all(12), children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var i = 0; i < c.tasks.length; i++)
          ChoiceChip(
            label: Text(c.tasks[i].id),
            selected: i == _current,
            showCheckmark: false,
            avatar: _isAnswered(c.tasks[i]) && c.tasks[i].type != TaskType.manual ? const Icon(Icons.check, size: 16) : null,
            onSelected: (_) => setState(() => _current = i),
          ),
      ]),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('Úloha ${t.id}', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              Text('max. ${t.points} b.'),
            ]),
            if (t.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(t.text, style: Theme.of(context).textTheme.bodyLarge),
            ],
            const SizedBox(height: 12),
            AnswerInput(key: ValueKey(t.id), task: t, answers: _answers, onChanged: () => setState(() {})),
            const SizedBox(height: 8),
            Tooltip(
              message: 'Otevře YouTube na začátku řešení. Pozor: opuštění aplikace na déle než 30 s pozastaví test.',
              child: TextButton.icon(
                icon: const Icon(Icons.smart_display_outlined, color: Colors.red),
                label: Text(t.videoT != null ? 'Videořešení úlohy (od ${_fmt(Duration(seconds: t.videoT!))})' : 'Videořešení úlohy'),
                onPressed: () => openExternal(videoUrlFor(test, c, t)),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        OutlinedButton.icon(
          onPressed: _current > 0 ? () => setState(() => _current--) : null,
          icon: const Icon(Icons.chevron_left),
          label: const Text('Předchozí'),
        ),
        const Spacer(),
        FilledButton.tonalIcon(
          onPressed: _current < c.tasks.length - 1 ? () => setState(() => _current++) : null,
          icon: const Icon(Icons.chevron_right),
          label: const Text('Další'),
        ),
      ]),
    ]);
  }
}
