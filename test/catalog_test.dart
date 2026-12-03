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
}
