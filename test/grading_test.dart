import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:priprava_na_testy/models.dart';
import 'package:priprava_na_testy/services/grading.dart';

TestContent load(String id) {
  final j = jsonDecode(File('assets/tests/$id.json').readAsStringSync()) as Map<String, dynamic>;
  return TestContent(tasks: (j['tasks'] as List).map((e) => TaskDef.fromJson(e as Map<String, dynamic>)).toList());
}

/// Vyplní všechny automaticky hodnotitelné úlohy správnou odpovědí.
Map<String, String> perfect(TestContent c) {
  final a = <String, String>{};
  for (final t in c.tasks) {
    if (t.items.isNotEmpty) {
      for (final i in t.items) {
        a[i.id] = i.answer;
      }
    } else if (t.answer != null) {
      a[t.id] = t.answer!;
    }
  }
  return a;
}

void main() {
  final ids = Directory('assets/tests')
      .listSync()
      .whereType<File>()
      .map((f) => f.uri.pathSegments.last.replaceAll('.json', ''))
      .toList();

  for (final id in ids) {
    test('$id: správné odpovědi = max. body (bez ručně hodnocených)', () {
      final c = load(id);
      final manual = {for (final t in c.tasks.where((t) => t.type == TaskType.manual)) t.id: t.points};
      final r = gradeAll(c, perfect(c), manual);
      expect(r.points, r.maxPoints);
      if (id != 'demo-prij-m') expect(r.maxPoints, 50);
    });
  }

  test('číselné odpovědi s jednotkou a mezerami', () {
    final t = TaskDef(id: '2', type: TaskType.number, text: '', points: 2, answer: '3140');
    expect(answerMatches('3 140 cm3', t), isTrue);
    expect(answerMatches('3140,0', t), isTrue);
    expect(answerMatches('3141', t), isFalse);
    final x = TaskDef(id: '5', type: TaskType.number, text: '', points: 2, answer: '-1.1');
    expect(answerMatches('x = −1,1', x), isTrue);
  });

  test('zlomky se nepovažují za čísla', () {
    final t = TaskDef(id: '3', type: TaskType.text, text: '', points: 2, answer: '13/3');
    expect(answerMatches('13 / 3', t), isTrue);
    expect(answerMatches('13', t), isFalse);
  });

  test('úloha „vypiš slova“ – body podle počtu chyb', () {
    final t = TaskDef(id: '7', type: TaskType.words, text: '', points: 3, answer: 'zhruba, totiž, během');
    int pts(String a) => gradeTask(t, {'7': a}, {}).points;
    expect(pts('Zhruba, totiž, během'), 3);
    expect(pts('zhruba totiž'), 2);
    expect(pts('zhruba, něhož'), 0); // 1 navíc + 2 chybí = 3 chyby
  });

  test('ANO/NE skupina s dílčím bodováním', () {
    final c = load('prij-c-2024-1r');
    final t = c.tasks.firstWhere((t) => t.id == '6');
    expect(gradeTask(t, {'6.1': 'ANO', '6.2': 'ANO', '6.3': 'NE', '6.4': 'ANO'}, {}).points, 1);
    expect(gradeTask(t, {'6.1': 'ANO', '6.2': 'NE', '6.3': 'ANO', '6.4': 'ANO'}, {}).points, 0);
  });

  test('seřazení – body jen za úplně správné pořadí', () {
    final c = load('prij-c-2024-1r');
    final t = c.tasks.firstWhere((t) => t.id == '14');
    final ok = {for (final i in t.items) i.id: i.answer};
    expect(gradeTask(t, ok, {}).points, 3);
    expect(gradeTask(t, {...ok, '14.1': 'A'}, {}).points, 0);
  });
}
