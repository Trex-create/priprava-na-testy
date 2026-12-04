// Slabá témata a „dopad na body“.
//
// Pro každou kombinaci zkouška + předmět + téma (tag):
//   bodyZaTest  = Σ bodů úloh s tímto tagem ve všech testech / počet testů
//                 (úloha se 2 tagy dává každému polovinu bodů),
//   úspěšnost   = získané / možné body v úlohách s tagem, z posledního
//                 vyhodnocení každého testu, který uživatel vyplnil,
//   dopad       = bodyZaTest × (1 − úspěšnost)
//               = kolik bodů průměrně v jednom testu přibude, když se téma naučí.
import '../models.dart';
import 'storage.dart';

class TopicOccurrence {
  final TestEntry test;
  final List<TaskDef> tasks;
  TopicOccurrence(this.test, this.tasks);
  int get points => tasks.fold(0, (a, t) => a + t.points);
}

class TopicStat {
  final Topic topic;
  final Exam exam;
  final Subject subject;
  double pointsPerTest = 0; // průměrně bodů z tohoto tématu v jednom testu
  int earned = 0; // získané body (vyplněné úlohy)
  int attempted = 0; // možné body ve vyplněných úlohách
  final List<TopicOccurrence> occurrences = [];

  TopicStat(this.topic, this.exam, this.subject);

  bool get hasData => attempted > 0;
  double get mastery => attempted == 0 ? 0 : earned / attempted;

  /// Body, které lze průměrně v testu získat navíc, když se téma naučí.
  double get impact => hasData ? pointsPerTest * (1 - mastery) : pointsPerTest;

  /// Slabé téma: aspoň 2 vyzkoušené body, úspěšnost pod 60 % a dopad ≥ 0,3 b.
  bool get isWeak => attempted >= 2 && mastery < 0.6 && impact >= 0.3;
}

class TopicStats {
  /// Spočítá statistiky všech témat (zkouška × předmět × téma).
  static Future<List<TopicStat>> compute() async {
    final cat = await Catalog.load();
    final stats = <String, TopicStat>{};
    final testsCount = <String, int>{};
    final shares = <String, double>{};

    for (final test in cat.tests.where((t) => t.year != 0)) {
      final content = await Catalog.contentCached(test);
      if (content == null) continue;
      final es = '${test.exam.name}/${test.subject.name}';
      testsCount[es] = (testsCount[es] ?? 0) + 1;
      final results = Store.I.taskResults(test.id);
      final byTopic = <String, List<TaskDef>>{};
      for (final task in content.tasks) {
        for (final tag in task.tags) {
          final topic = cat.topic(tag);
          if (topic == null) continue;
          final key = '$es/$tag';
          final s = stats.putIfAbsent(key, () => TopicStat(topic, test.exam, test.subject));
          shares[key] = (shares[key] ?? 0) + task.points / task.tags.length;
          (byTopic[key] ??= []).add(task);
          final r = results[task.id];
          if (r != null) {
            s.earned += r.$1;
            s.attempted += r.$2;
          }
        }
      }
      for (final e in byTopic.entries) {
        stats[e.key]!.occurrences.add(TopicOccurrence(test, e.value));
      }
    }
    for (final e in stats.entries) {
      final es = e.key.substring(0, e.key.lastIndexOf('/'));
      e.value.pointsPerTest = (shares[e.key] ?? 0) / (testsCount[es] ?? 1);
      e.value.occurrences.sort((a, b) => b.test.year.compareTo(a.test.year));
    }
    return stats.values.toList();
  }

  /// Slabá témata seřazená podle dopadu na body (největší první).
  static Future<List<TopicStat>> weak() async {
    final all = await compute();
    return all.where((s) => s.isWeak).toList()..sort((a, b) => b.impact.compareTo(a.impact));
  }

  /// Statistika jednoho tématu pro danou zkoušku a předmět.
  static Future<TopicStat?> one(String topicId, Exam exam, Subject subject) async {
    for (final s in await compute()) {
      if (s.topic.id == topicId && s.exam == exam && s.subject == subject) return s;
    }
    return null;
  }
}

/// „+2,4 b.“ – čeština s desetinnou čárkou.
String fmtPoints(double p) => '${p.toStringAsFixed(1).replaceAll('.', ',')} b.';
