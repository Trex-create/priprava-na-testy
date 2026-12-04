// Lokální úložiště (SharedPreferences) – bez účtu, vše zůstává v zařízení.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BestScore {
  final int points;
  final int maxPoints;
  final DateTime when;
  BestScore(this.points, this.maxPoints, this.when);
  double get percent => maxPoints == 0 ? 0 : points * 100 / maxPoints;
  Map<String, dynamic> toJson() => {'p': points, 'm': maxPoints, 'w': when.toIso8601String()};
  static BestScore fromJson(Map<String, dynamic> j) =>
      BestScore(j['p'] as int, j['m'] as int, DateTime.tryParse(j['w'] as String? ?? '') ?? DateTime.now());
}

enum PrinterKind { system, ipp, raw9100 }

class SavedPrinter {
  final String id; // URL systémové tiskárny / host:port / BT adresa
  final String name;
  final PrinterKind kind;
  final String connection; // 'Wi-Fi', 'LAN', 'Systém'
  SavedPrinter({required this.id, required this.name, required this.kind, required this.connection});
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'kind': kind.name, 'conn': connection};
  static SavedPrinter fromJson(Map<String, dynamic> j) => SavedPrinter(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: PrinterKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => PrinterKind.system),
        connection: j['conn'] as String? ?? '',
      );
}

class QueueItem {
  final String testId;
  bool withSolution;
  QueueItem(this.testId, {this.withSolution = false});
  Map<String, dynamic> toJson() => {'t': testId, 's': withSolution};
  static QueueItem fromJson(Map<String, dynamic> j) => QueueItem(j['t'] as String, withSolution: j['s'] as bool? ?? false);
}

enum MusicSource { classroom, off, youtube1, youtube2, localFile }

class Store {
  Store._(this._p);
  final SharedPreferences _p;
  static late Store I;

  static Future<void> init() async {
    I = Store._(await SharedPreferences.getInstance());
  }

  // --- čas navíc (minuty, násobky 5) ---
  int get extraMinutes => _p.getInt('extraMinutes') ?? 0;
  Future<void> setExtraMinutes(int m) => _p.setInt('extraMinutes', (m ~/ 5) * 5);

  // --- nejlepší skóre ---
  BestScore? best(String testId) {
    final s = _p.getString('best:$testId');
    return s == null ? null : BestScore.fromJson(jsonDecode(s) as Map<String, dynamic>);
  }

  /// Uloží skóre, pokud je lepší než dosavadní. Vrací true při novém rekordu.
  Future<bool> submitScore(String testId, int points, int maxPoints) async {
    final b = best(testId);
    if (b != null && b.percent >= (maxPoints == 0 ? 0 : points * 100 / maxPoints)) return false;
    await _p.setString('best:$testId', jsonEncode(BestScore(points, maxPoints, DateTime.now()).toJson()));
    return true;
  }

  Future<void> resetScore(String testId) => _p.remove('best:$testId');

  // --- body po úlohách z posledního pokusu (pro slabá témata) ---
  /// Zvýší se po každém uložení – hlavní menu podle toho přepočítá témata.
  final ValueNotifier<int> resultsVersion = ValueNotifier(0);

  /// id úlohy -> (získané body, max. body) z posledního vyhodnocení testu.
  Map<String, (int, int)> taskResults(String testId) {
    final s = _p.getString('tasks:$testId');
    if (s == null) return {};
    final j = jsonDecode(s) as Map<String, dynamic>;
    return {
      for (final e in (j['r'] as Map<String, dynamic>).entries)
        e.key: ((e.value as List)[0] as int, (e.value as List)[1] as int),
    };
  }

  Future<void> saveTaskResults(String testId, Map<String, (int, int)> results) async {
    await _p.setString(
      'tasks:$testId',
      jsonEncode({
        'w': DateTime.now().toIso8601String(),
        'r': {for (final e in results.entries) e.key: [e.value.$1, e.value.$2]},
      }),
    );
    resultsVersion.value++;
  }

  // --- tisková fronta ---
  List<QueueItem> get queue => (_p.getStringList('queue') ?? [])
      .map((s) => QueueItem.fromJson(jsonDecode(s) as Map<String, dynamic>))
      .toList();
  Future<void> saveQueue(List<QueueItem> q) =>
      _p.setStringList('queue', q.map((e) => jsonEncode(e.toJson())).toList());
  Future<bool> addToQueue(String testId) async {
    final q = queue;
    if (q.any((e) => e.testId == testId)) return false;
    q.add(QueueItem(testId));
    await saveQueue(q);
    return true;
  }

  // --- spárované tiskárny ---
  List<SavedPrinter> get printers => (_p.getStringList('printers') ?? [])
      .map((s) => jsonDecode(s) as Map<String, dynamic>)
      .where((j) => j['kind'] != 'bluetooth') // Bluetooth tisk byl odebrán
      .map(SavedPrinter.fromJson)
      .toList();
  Future<void> savePrinters(List<SavedPrinter> l) =>
      _p.setStringList('printers', l.map((e) => jsonEncode(e.toJson())).toList());
  Future<void> addPrinter(SavedPrinter p) async {
    final l = printers..removeWhere((e) => e.id == p.id);
    l.add(p);
    await savePrinters(l);
  }

  String? get defaultPrinterId => _p.getString('defaultPrinter');
  Future<void> setDefaultPrinter(String? id) =>
      id == null ? _p.remove('defaultPrinter') : _p.setString('defaultPrinter', id);

  // --- hudba ---
  MusicSource get music => MusicSource.values.firstWhere((m) => m.name == _p.getString('music'), orElse: () => MusicSource.classroom);
  Future<void> setMusic(MusicSource m) => _p.setString('music', m.name);
  String? get musicFile => _p.getString('musicFile');
  Future<void> setMusicFile(String? f) => f == null ? _p.remove('musicFile') : _p.setString('musicFile', f);

  // --- režim Nerušit ---
  bool get dndAsked => _p.getBool('dndAsked') ?? false;
  Future<void> setDndAsked() => _p.setBool('dndAsked', true);
}
