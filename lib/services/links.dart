// Otevírání videí (YouTube aplikace / prohlížeč s časem), kanálů a e-mailu.
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models.dart';

/// Přidá k YouTube odkazu časovou značku (sekundy) – YouTube aplikace i web
/// pak začnou přehrávat přesně od začátku řešení úlohy.
String withTimestamp(String url, int? seconds) {
  if (seconds == null || seconds <= 0) return url;
  final u = Uri.parse(url);
  final q = Map<String, String>.from(u.queryParameters)..['t'] = '${seconds}s';
  return u.replace(queryParameters: q).toString();
}

/// Odkaz na video k úloze; když přesný čas ještě není v datech,
/// otevře se vyhledávání na kanálu.
String videoUrlFor(TestEntry test, TestContent? content, TaskDef? task) {
  final base = task?.videoUrl ?? content?.videoUrl;
  if (base != null) return withTimestamp(base, task?.videoT);
  final channel = test.subject == Subject.matematika ? kChannels[0].url : kChannels[1].url;
  final q = Uri.encodeQueryComponent(
      '${examLabel(test.exam)} ${subjectLabel(test.subject)} ${test.year} ${test.term}${task != null ? ' úloha ${task.id}' : ''}');
  return '$channel/search?query=$q';
}

Future<bool> openExternal(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Sdílení: e-mail s odkazem na stažení PC verze (ne testový soubor).
Future<bool> shareDownloadByEmail() {
  const subject = 'Příprava na přijímačky a maturitu – aplikace pro PC';
  const body = 'Ahoj,\n\n'
      'posílám ti aplikaci na procvičování didaktických testů z češtiny a matematiky '
      '(přijímačky i maturita) – časomíra, videorozbory úloh, tisk testů.\n\n'
      'Verze pro Windows (.exe) ke stažení:\n$kDownloadPageUrl\n\n'
      'Stáhni soubor PripravaNaTesty-Windows.zip, rozbal ho a spusť priprava_na_testy.exe.\n'
      'Funguje bez registrace, vše se ukládá jen v počítači.\n\n'
      'Hodně štěstí u testů!';
  final uri = Uri(
    scheme: 'mailto',
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  return launchUrl(uri);
}
