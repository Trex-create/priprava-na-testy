import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:priprava_na_testy/models.dart';

void main() {
  final j = jsonDecode(File('assets/catalog.json').readAsStringSync()) as Map<String, dynamic>;
  final defaults = j['defaults'] as Map<String, dynamic>;
  final tests = (j['tests'] as List).map((e) => TestEntry.fromJson(e as Map<String, dynamic>, defaults)).toList();

  test('každý test kromě ukázky má kód z PDF', () {
    final missing = tests.where((t) => t.year != 0 && t.code == null).map((t) => t.id).toList();
    expect(missing, isEmpty);
  });

  test('hledání podle kódu, roku a termínu', () {
    List<String> find(String q) => tests.where((t) => t.matches(q)).map((t) => t.id).toList();
    expect(find('C9PAD25C0T01'), ['prij-c-2025-1r']);
    expect(find('c9pad25c0t01'), ['prij-c-2025-1r']);
    expect(find('maturita 2023 podzim matematika'), contains('mat-m-2023-podzim'));
    expect(find('2024 řádný').every((id) => id.contains('2024')), isTrue);
  });

  test('videořešení jsou celé testy z YouTube bez časových značek', () {
    final withVideo = tests.where((t) => t.videos.isNotEmpty).toList();
    expect(withVideo.length, greaterThanOrEqualTo(20));
    for (final t in withVideo) {
      for (final v in t.videos) {
        expect(v.url, startsWith('https://www.youtube.com/watch?v='));
        expect(v.url.contains('&t='), isFalse);
      }
    }
    expect(tests.firstWhere((t) => t.id == 'prij-m-2024-1r').videos.single.url, contains('jPGXWUmZwSw'));
  });

  group('typové úlohy (tagy)', () {
    final topics = ((jsonDecode(File('assets/topics.json').readAsStringSync()) as Map)['topics'] as List)
        .map((e) => Topic.fromJson(e as Map<String, dynamic>))
        .toList();
    final ids = topics.map((t) => t.id).toSet();
    final names = {for (final t in topics) t.id: t.name};

    test('každá úloha má tag a tagy existují v topics.json se správným předmětem', () {
      for (final t in tests) {
        final f = File('assets/tests/${t.id}.json');
        if (!f.existsSync()) continue; // test bez naimportovaného klíče
        final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        for (final task in (j['tasks'] as List).map((e) => TaskDef.fromJson(e as Map<String, dynamic>))) {
          expect(task.tags, isNotEmpty, reason: '${t.id}/${task.id}');
          for (final tag in task.tags) {
            expect(ids, contains(tag));
            expect(topics.firstWhere((x) => x.id == tag).subject, t.subject, reason: '${t.id}/${task.id} $tag');
          }
        }
        if (t.year != 0) expect(t.tags, isNotEmpty, reason: t.id);
      }
    });

    test('hledání testů podle typu úlohy', () {
      final hits = tests.where((t) => t.matches('konstrukční', tagNames: names)).toList();
      expect(hits, isNotEmpty);
      expect(hits.every((t) => t.subject == Subject.matematika), isTrue);
      expect(topics.where((t) => t.matches('smesi')).map((t) => t.id), ['smesi']);
    });

    test('úlohy mají stranu PDF pro procvičování typu úlohy', () {
      var all = 0, withPage = 0;
      for (final f in Directory('assets/tests').listSync().whereType<File>()) {
        for (final e in ((jsonDecode(f.readAsStringSync()) as Map)['tasks'] as List)) {
          all++;
          if (e['page'] != null) withPage++;
        }
      }
      expect(withPage / all, greaterThan(0.95));
      final j = jsonDecode(File('assets/tests/prij-m-2024-1r.json').readAsStringSync()) as Map<String, dynamic>;
      expect((j['tasks'] as List).firstWhere((e) => e['id'] == '9')['page'], 8);
    });

    test('úlohy v konstrukčních zadáních mají tag konstrukce', () {
      final j = jsonDecode(File('assets/tests/prij-m-2025-1r.json').readAsStringSync()) as Map<String, dynamic>;
      final t9 = (j['tasks'] as List).firstWhere((e) => e['id'] == '9');
      expect(t9['tags'], ['konstrukce']);
    });
  });
}
