// Datový model katalogu testů a úloh.
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

enum Exam { prijimacky, maturita }

enum Subject { cestina, matematika }

String examLabel(Exam e) => e == Exam.prijimacky ? 'Přijímačky' : 'Maturita';
String subjectLabel(Subject s) => s == Subject.cestina ? 'Čeština' : 'Matematika';

class TestEntry {
  final String id;
  final Exam exam;
  final Subject subject;
  final int year; // 0 = ukázkový test
  final String term;
  final int durationMin;
  final int maxPoints;
  final String? pdfTest;
  final String? pdfKey;
  final String? pdfSheet;
  final String? solutionPage;
  final String? tasksFile;

  TestEntry({
    required this.id,
    required this.exam,
    required this.subject,
    required this.year,
    required this.term,
    required this.durationMin,
    required this.maxPoints,
    this.pdfTest,
    this.pdfKey,
    this.pdfSheet,
    this.solutionPage,
    this.tasksFile,
  });

  String get yearLabel => year == 0 ? 'Ukázka' : '$year';
  String get title => '${examLabel(exam)} · ${subjectLabel(subject)} · $yearLabel · $term';

  factory TestEntry.fromJson(Map<String, dynamic> j, Map<String, dynamic> defaults) {
    final exam = j['exam'] == 'maturita' ? Exam.maturita : Exam.prijimacky;
    final subject = j['subject'] == 'cestina' ? Subject.cestina : Subject.matematika;
    final d = (defaults[j['exam']] as Map<String, dynamic>?)?[j['subject']] as Map<String, dynamic>? ?? {};
    return TestEntry(
      id: j['id'] as String,
      exam: exam,
      subject: subject,
      year: (j['year'] as num).toInt(),
      term: j['term'] as String? ?? '',
      durationMin: ((j['durationMin'] ?? d['durationMin'] ?? 60) as num).toInt(),
      maxPoints: ((j['maxPoints'] ?? d['maxPoints'] ?? 50) as num).toInt(),
      pdfTest: j['pdfTest'] as String?,
      pdfKey: j['pdfKey'] as String?,
      pdfSheet: j['pdfSheet'] as String?,
      solutionPage: j['solutionPage'] as String?,
      tasksFile: j['tasksFile'] as String? ?? 'assets/tests/${j['id']}.json',
    );
  }
}

/// words = vypiš slova (bodování: max − počet chyb; chyba = chybějící nebo navíc zapsané slovo)
/// numbers = skupina číselných podúloh s dílčím bodováním podle počtu správných
enum TaskType { number, text, words, choice, yesno, match, numbers, manual }

TaskType _parseType(String? s) => switch (s) {
      'number' => TaskType.number,
      'text' => TaskType.text,
      'words' => TaskType.words,
      'choice' => TaskType.choice,
      'yesno' => TaskType.yesno,
      'match' => TaskType.match,
      'numbers' => TaskType.numbers,
      _ => TaskType.manual,
    };

class SubItem {
  final String id;
  final String text;
  final String answer;
  SubItem(this.id, this.text, this.answer);
}

class TaskDef {
  final String id;
  final TaskType type;
  final String text;
  final int points; // max. body (u skupin dopočteno ze scoring)
  final String? answer;
  final List<String> accept;
  final List<String> options;
  final List<SubItem> items;
  final List<List<int>> scoring; // [[počet správně, body], ...]
  final String solution;
  final int? videoT; // sekunda ve videu, kde začíná řešení
  final String? videoUrl; // přepíše video testu

  TaskDef({
    required this.id,
    required this.type,
    required this.text,
    required this.points,
    this.answer,
    this.accept = const [],
    this.options = const [],
    this.items = const [],
    this.scoring = const [],
    this.solution = '',
    this.videoT,
    this.videoUrl,
  });

  factory TaskDef.fromJson(Map<String, dynamic> j) {
    final items = ((j['items'] as List?) ?? [])
        .map((e) => SubItem(e['id'] as String, e['text'] as String? ?? '', '${e['answer']}'))
        .toList();
    final scoring = ((j['scoring'] as List?) ?? [])
        .map((e) => (e as List).map((x) => (x as num).toInt()).toList())
        .toList();
    int pts;
    if (j['points'] != null) {
      pts = (j['points'] as num).toInt();
    } else if (scoring.isNotEmpty) {
      pts = scoring.map((e) => e[1]).reduce((a, b) => a > b ? a : b);
    } else {
      pts = items.isEmpty ? 1 : items.length;
    }
    return TaskDef(
      id: '${j['id']}',
      type: _parseType(j['type'] as String?),
      text: j['text'] as String? ?? '',
      points: pts,
      answer: j['answer']?.toString(),
      accept: ((j['accept'] as List?) ?? []).map((e) => '$e').toList(),
      options: ((j['options'] as List?) ?? []).map((e) => '$e').toList(),
      items: items,
      scoring: scoring,
      solution: j['solution'] as String? ?? '',
      videoT: (j['videoT'] as num?)?.toInt(),
      videoUrl: j['videoUrl'] as String?,
    );
  }

  /// Písmena možností (A, B, C…) – z textu „A) …“ nebo pořadí.
  List<String> get optionLetters => [
        for (var i = 0; i < options.length; i++)
          RegExp(r'^\s*([A-Z])\)').firstMatch(options[i])?.group(1) ?? String.fromCharCode(65 + i)
      ];

  bool get autoGradable => type != TaskType.manual;
}

class TestContent {
  final String? videoUrl;
  final String? videoChannel;
  final List<TaskDef> tasks;
  TestContent({this.videoUrl, this.videoChannel, required this.tasks});

  int get maxPoints => tasks.fold(0, (a, t) => a + t.points);
}

class Catalog {
  final List<TestEntry> tests;
  Catalog(this.tests);

  static Catalog? _cache;

  static Future<Catalog> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/catalog.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final defaults = j['defaults'] as Map<String, dynamic>? ?? {};
    final tests = (j['tests'] as List)
        .map((e) => TestEntry.fromJson(e as Map<String, dynamic>, defaults))
        .toList();
    return _cache = Catalog(tests);
  }

  List<TestEntry> forSubject(Exam e, Subject s) =>
      tests.where((t) => t.exam == e && t.subject == s).toList();

  TestEntry? byId(String id) {
    for (final t in tests) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Načte úlohy testu; vrátí null, pokud klíč zatím není naimportovaný.
  static Future<TestContent?> loadContent(TestEntry t) async {
    if (t.tasksFile == null) return null;
    try {
      final raw = await rootBundle.loadString(t.tasksFile!);
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final v = j['video'] as Map<String, dynamic>?;
      return TestContent(
        videoUrl: v?['url'] as String?,
        videoChannel: v?['channel'] as String?,
        tasks: (j['tasks'] as List).map((e) => TaskDef.fromJson(e as Map<String, dynamic>)).toList(),
      );
    } catch (_) {
      return null;
    }
  }
}
