// Otevírání videí (YouTube aplikace / prohlížeč s časem), kanálů a e-mailu.
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models.dart';

/// Když k testu není videořešení celého testu v katalogu, hledá se na kanálu
/// podle roku, termínu a typu zkoušky.
String videoSearchUrl(TestEntry test) {
  final channel = test.subject == Subject.matematika ? kChannels[0].url : kChannels[1].url;
  final q = Uri.encodeQueryComponent('${examLabel(test.exam)} ${subjectLabel(test.subject)} ${test.year} ${test.term} řešení');
  return '$channel/search?query=$q';
}

/// Videa k typové úloze: hledání na kanálu (Marek Valášek jen u matematiky,
/// Tomáš Chabada u obou předmětů) a obecné hledání na YouTube.
List<({String label, String url})> topicVideoLinks(Topic topic, Exam exam) {
  final ex = exam == Exam.prijimacky ? 'přijímačky' : 'maturita';
  final q = Uri.encodeQueryComponent('${topic.query} $ex');
  return [
    for (final v in topic.videos) (label: v.channel.isEmpty ? 'Video' : v.channel, url: v.url),
    if (topic.subject == Subject.matematika) (label: kChannels[0].name, url: '${kChannels[0].url}/search?query=$q'),
    (label: kChannels[1].name, url: '${kChannels[1].url}/search?query=$q'),
    (
      label: 'YouTube',
      url: 'https://www.youtube.com/results?search_query='
          '${Uri.encodeQueryComponent('${topic.query} ${subjectLabel(topic.subject).toLowerCase()} $ex')}'
    ),
  ];
}

/// PDF s řešením: oficiální klíč, jinak stránka s řešením, jinak zadání.
String? solutionPdfUrl(TestEntry test) => test.pdfKey ?? test.solutionPage ?? test.pdfTest;

Future<bool> openExternal(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Sdílení: e-mail s odkazem na stažení PC verze (ne testový soubor).
Future<bool> shareDownloadByEmail() {
  const subject = 'Příprava na přijímačky a maturitu – aplikace pro PC';
  const body = 'Ahoj,\n\n'
      'posílám ti aplikaci na procvičování didaktických testů z češtiny a matematiky '
      '(přijímačky i maturita) – časomíra, videorozbory úloh, tisk testů.\n\n'
      'Verze pro Windows (.exe) ke stažení:\n$kDownloadPageUrl\n\n'
      'Stáhni soubor PripravaNaTesty-Setup.exe a spusť ho – aplikaci nainstaluje a vytvoří zástupce na ploše.\n'
      'Funguje bez registrace, vše se ukládá jen v počítači.\n\n'
      'Hodně štěstí u testů!';
  final uri = Uri(
    scheme: 'mailto',
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  return launchUrl(uri);
}
