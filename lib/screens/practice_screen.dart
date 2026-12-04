// Režim „Procvičit“: interaktivní test, časomíra (+ čas navíc), závěrečný
// odpočet, hudba, potlačení oznámení a kontrola opuštění aplikace.
// S parametrem [topic] je to procvičování jednoho typu úlohy: jen úlohy
// s tímto tagem, bez časomíry, ruchu třídy a kontroly opuštění; zadání
// v PDF se samo posune na stranu s aktuální úlohou.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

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
import '../widgets/paper.dart';
import 'result_screen.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, required this.test, this.topic, this.queue = const []});
  final TestEntry test;

  /// Procvičování jen úloh tohoto typu (null = celý test).
  final Topic? topic;

  /// Další testy se stejným typem úlohy (nabídnou se po vyhodnocení).
  final List<TestEntry> queue;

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
  bool get _drill => widget.topic != null;
  final Map<int, GlobalKey> _pageKeys = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _remaining = Duration(minutes: test.durationMin + Store.I.extraMinutes);
    _load();
  }

  Future<void> _load() async {
    _content = await Catalog.loadContent(test);
    if (_drill && _content != null) {
      _content = TestContent(tasks: _content!.tasks.where((t) => t.tags.contains(widget.topic!.id)).toList());
    }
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
        if (_drill && _pages.length == _currentPage) _scrollToTask();
      }
    } catch (e) {
      if (mounted) setState(() => _pdfError = 'Zadání se nepodařilo načíst: $e');
    }
  }

  // ---------------------------------------------------------------- start

  Future<void> _showStartDialog() async {
    if (_drill) return _showDrillDialog();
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
          const Text('Se startem testu se spustí ruch třídy (ztlumíš ho ikonou reproduktoru). '
              'Během testu se potlačí oznámení. Když aplikaci opustíš na déle než 30 s, test se pozastaví.'),
          const SizedBox(height: 6),
          const Text('Videořešení celého testu a PDF s řešením se zobrazí až po vyhodnocení. '
              'Displej zůstane během testu rozsvícený.'),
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
    _begin();
  }

  Future<void> _showDrillDialog() async {
    final c = _content;
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        title: Text('Typová úloha: ${widget.topic!.name}'),
        content: Text(c == null || c.tasks.isEmpty
            ? 'V tomto testu není úloha tohoto typu s klíčem.'
            : '${test.yearLabel} · ${test.term}\n'
                'Úlohy ${c.tasks.map((t) => t.id).join(', ')} (${c.maxPoints} b.). Bez časomíry – zadání se posune '
                'na stranu s úlohou. Celkové skóre testu se nemění, body se započítají do slabých témat.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Zpět')),
          if (c != null && c.tasks.isNotEmpty)
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Začít')),
        ],
      ),
    );
    if (go != true) {
      if (mounted) Navigator.pop(context);
      return;
    }
    if (!mounted) return;
    setState(() => _started = true);
    _keepScreenOn(true);
    _scrollToTask();
  }

  /// Strana PDF aktuální úlohy (od 1), nebo 0 když není známá.
  int get _currentPage => _content == null || _content!.tasks.isEmpty ? 0 : (_content!.tasks[_current].page ?? 0);

  void _goTo(int i) {
    setState(() => _current = i);
    if (_drill) _scrollToTask();
  }

  void _scrollToTask() {
    final p = _currentPage;
    if (p <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _pageKeys[p - 1]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300));
    });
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
    _keepScreenOn(true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  /// Displej zůstane během testu rozsvícený. Systém může zámek uvolnit
  /// (přechod na pozadí) – po návratu do aplikace se znovu zapne.
  /// Když zařízení zámek nepodporuje, test běží dál bez něj.
  Future<void> _keepScreenOn(bool on) async {
    try {
      if (on) {
        if (!await WakelockPlus.enabled) await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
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
    if (_drill) {
      if (state == AppLifecycleState.resumed) _keepScreenOn(true);
      return; // procvičování typu úlohy: bez kontroly opuštění
    }
    if (state == AppLifecycleState.resumed) {
      _keepScreenOn(true); // obnovení zámku displeje po návratu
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
    await _keepScreenOn(false);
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
          title: Text(_drill ? 'Vyhodnotit úlohy?' : 'Vyhodnotit test?'),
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
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            test: test,
            content: _content!,
            answers: _answers,
            timeUp: auto,
            topic: widget.topic,
            queue: widget.queue,
          ),
        ),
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
              OutlinedButton.icon(icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('Klíč (PDF)'),
                  onPressed: () => openExternal(test.pdfKey!)),
            if (test.solutionPage != null)
              OutlinedButton.icon(icon: const Icon(Icons.public), label: const Text('Řešení na webu'),
                  onPressed: () => openExternal(test.solutionPage!)),
            for (final v in test.videos)
              OutlinedButton.icon(icon: const Icon(Icons.smart_display_outlined, color: Colors.red),
                  label: Text('Videořešení · ${v.channel}'), onPressed: () => openExternal(v.url)),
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
      case TaskType.numbers:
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
            // telefon: zadání přes celou obrazovku, odpovědi ve vysouvacím „archu“
            return Stack(children: [
              Positioned.fill(child: Padding(padding: const EdgeInsets.only(bottom: 90), child: _pdfView())),
              DraggableScrollableSheet(
                initialChildSize: 0.42,
                minChildSize: 0.14,
                maxChildSize: 0.92,
                snap: true,
                snapSizes: const [0.14, 0.42, 0.92],
                builder: (context, sc) => Material(
                  elevation: 10,
                  color: Theme.of(context).bottomSheetTheme.backgroundColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    side: BorderSide(color: isDark(context) ? Pen.chalk.withValues(alpha: 0.3) : const Color(0xFF2457A6), width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _answerPanel(controller: sc, sheet: true),
                ),
              ),
            ]);
          });

    return PopScope(
      canPop: !_started || _finished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_drill ? '${widget.topic!.name} · ${test.yearLabel} · ${test.term}' : '${test.yearLabel} · ${test.term}',
              overflow: TextOverflow.ellipsis),
          actions: [
            if (_started && !_drill)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                // časomíra v políčkách archu; když dochází čas, podbarví ji zvýrazňovač
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (_paused) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.pause, size: 18)),
                  BoxedDigits(_fmt(_remaining), size: 15, highlight: low),
                ]),
              ),
            if (_started && !_finished && !_drill)
              IconButton(
                tooltip: MusicService.muted ? 'Zapnout ruch třídy' : 'Ztlumit ruch třídy',
                icon: Icon(MusicService.muted ? Icons.volume_off_outlined : Icons.volume_up_outlined),
                onPressed: () async {
                  await MusicService.toggleMute();
                  if (mounted) setState(() {});
                },
              ),
            if (_started && !_finished && !_drill)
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
    // Kolečko myši na PC jen posouvá stránky – InteractiveViewer by ho
    // přebíral jako zoom. Přiblížení dvěma prsty zůstává jen na telefonu.
    final touch = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
    // Column místo ListView.builder: všechny strany mají klíč a dá se na ně posunout.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(children: [
      for (var i = 0; i < _pages.length; i++)
      Builder(builder: (_) {
        final page = DecoratedBox(
          decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(blurRadius: 2, color: Colors.black26)]),
          child: Image.memory(_pages[i], fit: BoxFit.contain),
        );
        return Padding(
          key: _pageKeys.putIfAbsent(i, GlobalKey.new),
          padding: const EdgeInsets.only(bottom: 8),
          child: touch ? InteractiveViewer(maxScale: 4, child: page) : page,
        );
      }),
      ]),
    );
  }

  /// Mřížka úloh ve stylu záznamového archu: vyplněné šedě, aktuální zvýrazňovačem.
  Widget _archGrid(TestContent c) {
    final dark = isDark(context);
    final ink = dark ? Pen.chalk : const Color(0xFF2457A6);
    return Wrap(spacing: 4, runSpacing: 4, children: [
      for (var i = 0; i < c.tasks.length; i++)
        Semantics(
          button: true,
          selected: i == _current,
          label: 'Úloha ${c.tasks[i].id}',
          child: InkWell(
            onTap: () => _goTo(i),
            child: Container(
              width: 44,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == _current
                    ? (dark ? Pen.chalkYellow : Pen.marker)
                    : (_isAnswered(c.tasks[i]) && c.tasks[i].type != TaskType.manual
                        ? ink.withValues(alpha: 0.14)
                        : Colors.transparent),
                border: Border.all(color: ink, width: 1.2),
              ),
              child: Text(c.tasks[i].id,
                  style: archDigits(size: 13, color: i == _current && dark ? Pen.board : (i == _current ? Pen.graphite : ink))),
            ),
          ),
        ),
    ]);
  }

  Widget _answerPanel({ScrollController? controller, bool sheet = false}) {
    final c = _content;
    if (c == null) {
      return ListView(controller: controller, padding: const EdgeInsets.all(16), children: [
        if (sheet) const _Grab(),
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
    return ListView(controller: controller, padding: const EdgeInsets.all(12), children: [
      if (sheet) const _Grab(),
      if (sheet)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('Záznamový arch · úloha ${t.id} · max. ${t.points} b.', style: Theme.of(context).textTheme.labelLarge),
        ),
      _archGrid(c),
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
            // videořešení se ukáže až ve vyhodnocení
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        OutlinedButton.icon(
          onPressed: _current > 0 ? () => _goTo(_current - 1) : null,
          icon: const Icon(Icons.chevron_left),
          label: const Text('Předchozí'),
        ),
        const Spacer(),
        FilledButton.tonalIcon(
          onPressed: _current < c.tasks.length - 1 ? () => _goTo(_current + 1) : null,
          icon: const Icon(Icons.chevron_right),
          label: const Text('Další'),
        ),
      ]),
    ]);
  }
}

/// Úchyt vysouvacího panelu.
class _Grab extends StatelessWidget {
  const _Grab();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2)),
        ),
      );
}
