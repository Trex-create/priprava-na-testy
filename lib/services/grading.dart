// Vyhodnocení odpovědí podle klíče (body za úlohu, dílčí body za skupiny).
import '../models.dart';

class TaskResult {
  final TaskDef task;
  final int points;
  final bool needsManual;
  final Map<String, bool> itemOk; // u skupinových úloh
  TaskResult(this.task, this.points, {this.needsManual = false, this.itemOk = const {}});
  bool get fullyCorrect => points >= task.points;
}

class GradeReport {
  final List<TaskResult> results;
  GradeReport(this.results);
  int get points => results.fold(0, (a, r) => a + r.points);
  int get maxPoints => results.fold(0, (a, r) => a + r.task.points);
  double get percent => maxPoints == 0 ? 0 : points * 100 / maxPoints;
}

String normalizeAnswer(String s) {
  var x = s.trim().toLowerCase();
  x = x.replaceAll('−', '-').replaceAll('–', '-').replaceAll(',', '.');
  x = x.replaceAll(RegExp(r'\s+'), ' ');
  x = x.replaceAllMapped(RegExp(r'\s*([=/:+*·-])\s*'), (m) => m.group(1)!);
  x = x.replaceAll(RegExp(r'\.$'), '');
  return x;
}

bool answerMatches(String user, TaskDef t) {
  final u = normalizeAnswer(user);
  if (u.isEmpty) return false;
  final candidates = <String>{if (t.answer != null) t.answer!, ...t.accept}.map(normalizeAnswer);
  if (candidates.contains(u)) return true;
  // shoda bez ohledu na mezery (některé klíče v PDF mezery ztrácí)
  final us = u.replaceAll(' ', '');
  if (candidates.any((c) => c.replaceAll(' ', '') == us)) return true;
  // číselné porovnání (36 = 36.0 = „36 cm“ = „x=36“ = „3 140“)
  final un = numericValue(u);
  if (un != null) {
    for (final c in candidates) {
      final cn = numericValue(c);
      if (cn != null && (cn - un).abs() < 1e-9) return true;
    }
  }
  return false;
}

/// Číslo z odpovědi; za číslem smí být jen jednotka (cm, cm2, cm³, hodin, %…).
double? numericValue(String s) {
  var x = s.replaceAll(' ', '').replaceFirst(RegExp(r'^[a-z]='), '');
  final m = RegExp(r'^(-?\d+(?:\.\d+)?)(.*)$').firstMatch(x);
  if (m == null) return null;
  final rest = m.group(2)!;
  if (rest.isNotEmpty && !RegExp(r'^[a-zá-ž°%²³]+[23]?$').hasMatch(rest)) return null;
  return double.tryParse(m.group(1)!);
}

/// Slova odpovědi: oddělená čárkou/mezerou, bez závorek; zvratné „se/si“ se nepočítá.
List<String> _words(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[()]'), ' ')
    .split(RegExp(r'[,;\s]+'))
    .map((w) => w.trim())
    .where((w) => w.isNotEmpty && w != 'se' && w != 'si')
    .toList();

/// Počet chyb u úlohy „vypiš slova“: nenalezená + navíc zapsaná slova.
int wordErrors(String user, String expected) {
  final u = _words(user).toSet();
  final e = _words(expected).toSet();
  return e.difference(u).length + u.difference(e).length;
}

int _groupPoints(TaskDef t, int correct) {
  if (t.scoring.isEmpty) return correct;
  final rules = [...t.scoring]..sort((a, b) => b[0].compareTo(a[0]));
  for (final r in rules) {
    if (correct >= r[0]) return r[1];
  }
  return 0;
}

TaskResult gradeTask(TaskDef t, Map<String, String> answers, Map<String, int> manual) {
  switch (t.type) {
    case TaskType.number:
    case TaskType.text:
      return TaskResult(t, answerMatches(answers[t.id] ?? '', t) ? t.points : 0);
    case TaskType.words:
      final err = wordErrors(answers[t.id] ?? '', t.answer ?? '');
      return TaskResult(t, (t.points - err).clamp(0, t.points));
    case TaskType.choice:
      final ok = (answers[t.id] ?? '').trim().toUpperCase() == (t.answer ?? '').trim().toUpperCase();
      return TaskResult(t, ok ? t.points : 0);
    case TaskType.yesno:
    case TaskType.match:
      final itemOk = <String, bool>{};
      for (final it in t.items) {
        itemOk[it.id] = (answers[it.id] ?? '').trim().toUpperCase() == it.answer.trim().toUpperCase();
      }
      final c = itemOk.values.where((v) => v).length;
      return TaskResult(t, _groupPoints(t, c), itemOk: itemOk);
    case TaskType.numbers:
      final itemOk = <String, bool>{};
      for (final it in t.items) {
        final probe = TaskDef(id: it.id, type: TaskType.number, text: '', points: 1, answer: it.answer);
        itemOk[it.id] = answerMatches(answers[it.id] ?? '', probe);
      }
      final c = itemOk.values.where((v) => v).length;
      return TaskResult(t, _groupPoints(t, c), itemOk: itemOk);
    case TaskType.manual:
      return TaskResult(t, (manual[t.id] ?? 0).clamp(0, t.points), needsManual: true);
  }
}

GradeReport gradeAll(TestContent c, Map<String, String> answers, Map<String, int> manual) =>
    GradeReport([for (final t in c.tasks) gradeTask(t, answers, manual)]);

/// Text správné odpovědi pro zobrazení.
String correctAnswerText(TaskDef t) {
  switch (t.type) {
    case TaskType.yesno:
    case TaskType.match:
    case TaskType.numbers:
      return t.items.map((i) => '${i.id}: ${i.answer}').join(', ');
    case TaskType.manual:
      return t.solution.isEmpty ? 'hodnotí se podle klíče' : t.solution;
    default:
      return t.answer ?? '';
  }
}
