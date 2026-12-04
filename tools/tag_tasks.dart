// Přiřadí úlohám tagy typových úloh (assets/topics.json) podle textu zadání.
//
// Použití:  dart run tools/tag_tasks.dart <složka s texty PDF>
//   - v složce jsou soubory <id testu>-test.txt (pdftotext -layout ze zadání),
//   - u každé úlohy v assets/tests/<id>.json doplní/přepíše pole "tags",
//   - u testu v assets/catalog.json doplní souhrnné "tags" (pro vyhledávání),
//   - vypíše přehled do tools/tags_review.txt (ke kontrole).
//
// Klasifikace je klíčovými slovy: znění úlohy (+ možnosti, podúlohy) má vyšší
// váhu, výchozí text k úloze nižší (jen matematika). Vybere se nejlepší téma
// a případně druhé, pokud má aspoň 75 % skóre prvního. Ruční opravy: změň
// "tags" přímo v JSON testu – skript je při dalším spuštění přepíše, proto
// výjimky zapisuj do mapy [overrides] níže.
import 'dart:convert';
import 'dart:io';

/// Ruční opravy: 'id testu/číslo úlohy' -> tagy.
/// Testy JPZ 2024 (1. a 2. řádný termín) jsou v PDF jen jako sken bez textu –
/// otagováno ručně podle náhledu stránek.
const Map<String, List<String>> overrides = {
  'prij-m-2024-1r/1': ['umernost', 'prace'],
  'prij-m-2024-1r/2': ['telesa'],
  'prij-m-2024-1r/3': ['zlomky'],
  'prij-m-2024-1r/4': ['vyrazy'],
  'prij-m-2024-1r/5': ['rovnice'],
  'prij-m-2024-1r/6': ['obvod-obsah', 'pythagoras'],
  'prij-m-2024-1r/7': ['slovni'],
  'prij-m-2024-1r/8': ['obvod-obsah'],
  'prij-m-2024-1r/9': ['konstrukce'],
  'prij-m-2024-1r/10': ['konstrukce'],
  'prij-m-2024-1r/11': ['uhly'],
  'prij-m-2024-1r/12': ['obvod-obsah'],
  'prij-m-2024-1r/13': ['obvod-obsah'],
  'prij-m-2024-1r/14': ['rovnice'],
  'prij-m-2024-1r/15': ['pomer'],
  'prij-m-2024-1r/16': ['procenta'],
  'prij-m-2024-2r/1': ['cisla'],
  'prij-m-2024-2r/2': ['pythagoras', 'procenta'],
  'prij-m-2024-2r/3': ['zlomky'],
  'prij-m-2024-2r/4': ['vyrazy'],
  'prij-m-2024-2r/5': ['rovnice'],
  'prij-m-2024-2r/6': ['obvod-obsah', 'pythagoras'],
  'prij-m-2024-2r/7': ['slovni', 'rovnice'],
  'prij-m-2024-2r/8': ['posloupnosti'],
  'prij-m-2024-2r/9': ['konstrukce'],
  'prij-m-2024-2r/10': ['konstrukce'],
  'prij-m-2024-2r/11': ['procenta'],
  'prij-m-2024-2r/12': ['slovni'],
  'prij-m-2024-2r/13': ['uhly'],
  'prij-m-2024-2r/14': ['obvod-obsah'],
  'prij-m-2024-2r/15': ['statistika', 'procenta'],
  'prij-m-2024-2r/16': ['procenta'],
};

/// Strany PDF u naskenovaných testů (hlavní úloha -> strana od 1).
const Map<String, Map<String, int>> pageOverrides = {
  'prij-m-2024-1r': {
    '1': 3, '2': 3, '3': 4, '4': 4, '5': 5, '6': 6, '7': 7, '8': 7, //
    '9': 8, '10': 9, '11': 10, '12': 11, '13': 11, '14': 12, '15': 12, '16': 13,
  },
  'prij-m-2024-2r': {
    '1': 3, '2': 3, '3': 4, '4': 4, '5': 5, '6': 6, '7': 7, '8': 8, //
    '9': 9, '10': 10, '11': 11, '12': 11, '13': 12, '14': 13, '15': 14, '16': 15,
  },
};

class Rule {
  final RegExp re;
  final double w;
  Rule(String pattern, this.w) : re = RegExp(_unicodeBoundaries(pattern), caseSensitive: false, unicode: true);
}

/// `\b` v Dartu zná jen ASCII písmena (č, ř… bere jako hranici) – nahradíme
/// hranicemi podle Unicode písmen.
String _unicodeBoundaries(String p) {
  final b = StringBuffer();
  for (var i = 0; i < p.length; i++) {
    if (p.startsWith(r'\b', i)) {
      final next = i + 2 < p.length ? p[i + 2] : '';
      final left = next.isNotEmpty && next != '|' && next != ')';
      b.write(left ? r'(?<![\p{L}\d])' : r'(?![\p{L}\d])');
      i++;
    } else {
      b.write(p[i]);
    }
  }
  return b.toString();
}

final Map<String, List<Rule>> mathRules = {
  'konstrukce': [Rule(r'sestrojte|narýsujte|konstrukc', 6)],
  'telesa': [Rule(r'litr', 1), Rule(r'válc|válec|kvádr|krychl|hranol|jehlan|kužel|koul|objem|povrch|těles|nádob|bazén|akvári|krabic', 2)],
  'pythagoras': [Rule(r'pythagor|přepon|odvěsn', 3), Rule(r'úhlopříčk', 1)],
  'obvod-obsah': [Rule(r'obvod|obsah|kruh|kružnic|čtver|obdélník|lichoběžník|rovnoběžník|kosočtver|plocha|rozloh|\bm2|cm2|pozem|záhon', 1.5)],
  'uhly': [Rule(r'úhel|úhl|°|stupn|trojúhelník|rovnoběžk|těžnic|výšk', 1.5)],
  'procenta': [Rule(r'%|procent|zdražen|zdraž|zlevn|sleva|slevu|slevou', 2)],
  'umernost': [Rule(r'úměr', 4), Rule(r'za kolik dní|stejným tempem|stejnou rychlostí|by stačil|vystačí|vystačil', 1.5)],
  'pomer': [Rule(r'poměr|měřítk|\bku\b', 2.5)],
  'pohyb': [Rule(r'rychlost|km/h|m/s|vyjel|vyjet|vyrazil|ujel|ujet|jízd|cyklist|vlak|chodec|běžec|předjel|dráh|naproti sobě', 2)],
  'prace': [Rule(r'společn\w* prác|sám by|sama by|samo by|čerpadl|napln|dělník|brigádník|za kolik hodin by|by práci|stroj', 2.5)],
  'smesi': [Rule(r'směs|roztok|koncentrac|smíchá|slitin|ředěn|\bšťáv', 3)],
  'statistika': [Rule(r'průměr|medián|modus|diagram|tabulk|četnost|známk|anket|statist|hlasoval', 2)],
  'posloupnosti': [Rule(r'posloupnost|obrazc|obrazec|\bčlen|kolikát|v řadě|řada|dalším kroku|krok', 2)],
  'zlomky': [Rule(r'zlom|základním tvaru|desetinn|smíšen|čtvrtin|třetin|polovin|pětin|osmin', 2)],
  'mocniny': [Rule(r'odmocn|√|mocnin', 2.5)],
  'vyrazy': [Rule(r'výraz|zjednodušte|upravte|rozložte|součin pomocí|vytkn|mnohočlen|dvojčlen|lomen|doplňte\w* (taková )?čísl\w*.*rovnost', 2.5)],
  'rovnice': [Rule(r'(?<!ne)rovnic', 1.5), Rule(r'řešte', 1)],
  'soustavy': [Rule(r'soustav', 4)],
  'kvadraticke': [Rule(r'kvadratick\w* rovnic|diskrimin', 4)],
  'nerovnice': [Rule(r'nerovnic|≤|≥', 4)],
  'funkce': [Rule(r'funkc|předpis|definiční obor|obor hodnot', 2.5), Rule(r'graf', 1)],
  'exp-log': [Rule(r'log|exponenciál|bakteri|poločas|rozpad', 3)],
  'goniometrie': [Rule(r'\bsin|\bcos|\btg\b|\bcotg|goniometr|radián', 3), Rule(r'π', 0.5)],
  'analyticka': [Rule(r'souřadnic|vektor|\boxy\b|obecnou rovnici|parametrick|směrnic', 3)],
  'kombinatorika': [Rule(r'pravděpodobn|kolik\w* různých|kolika způsob|kombinac|variac|permutac|kostk|náhodně|losu', 3)],
  'financni': [Rule(r'úrok|vklad|spořen|jistin|úvěr|půjčk|splát', 3)],
  'cisla': [Rule(r'dělitel|násob|prvočísl|nsd|nsn|zbytek|cifer|číslic|celých čísel|interval|množin|zaokrouhl|kolikrát', 2)],
  'slovni': [Rule(r'kolik korun|\bkč\b|korun|koupil|zaplatil|stál|výplat|\bplat|mzd|let\b|starš|mladš|věk', 1.2)],
};

/// Témata, která se na přijímačkách nevyskytují (jen maturita).
const maturitaOnly = {'funkce', 'exp-log', 'goniometrie', 'analyticka', 'financni', 'kvadraticke'};

final Map<String, List<Rule>> czRules = {
  'navaznost': [Rule(r'seřaď|návaznost|uspořád', 6)],
  'interpunkce': [Rule(r'interpunkc|čárk', 5)],
  'pravopis': [Rule(r'pravopis|zapsán\w* (s )?chyb|chybně zaps|velk\w* písmen|malým písmenem|doplňte\w*.*písmen|\bi/y|\bí/ý|\bs/z|mě/mně|správně zapsán|psaní', 4)],
  'spisovnost': [Rule(r'spisovn|tvar\w* (je )?chybn|chybně utvoř|jazykově správn|nesprávn\w* tvar|kodifik|jazykov\w* chyb|chybn\w* tvar', 3)],
  'souveti': [Rule(r'souvětí|vedlejší vět|hlavní vět|větn\w* celk|druh vedlejší|věta jednoduchá|souřadn|podřadn', 3)],
  'vetne-cleny': [Rule(r'podmět|přísud|předmět|příslovečn|přívlast|doplněk|větn\w* člen|skladebn|syntaktick', 3)],
  'slovni-druhy': [Rule(r'podstatn\w* jmén|přídavn\w* jmén|sloves|zájmen|příslov(?!ečn)|předlož|spojk|částic|citoslov|číslovk|ohebn|slovní dru|mluvnick|\bpád|skloň|časuj|jednotn\w* čísl|množn\w* čísl|\bvid\b|\brod\b|osob[aěuy]\b', 2)],
  'tvoreni-slov': [Rule(r'kořen|předpon|přípon|odvozen|slovotvor|stavb\w* slov|příbuzn|zkratk|složenin|morfém', 3), Rule(r'tvoř', 1)],
  'vyznam-slov': [Rule(r'význam|synonym|antonym|ustálen|fraz|přenesen|metafor|metonym|sousloví|nadřazen|podřazen|cizí slov|slovní spojení|homonym|mnohoznač|pojmenován', 2)],
  'literatura': [Rule(r'verš|rým|básn|báseň|literár|autor|žánr|román|povíd|drama|lyri|epi[kc]|vypravěč|postav|personifik|přirovnán|kalambur|slok|strof|bajk|pohád|pověst|balad|próz|\bdílo|\bdíla|spisovatel|básník', 2)],
  'sloh': [Rule(r'slohov|funkční styl|\bstyl|útvar|argument|komunikač|adresát|výklad|úvah|zpráv[ay]\b|publicist|odborn|charakteristik|vypravování|žádost|inzerát|dopis|záměr', 1.5)],
  'porozumeni': [
    Rule(r'odpovídá\w*\s+(výchozímu\s+)?text|vyplývá|vystihuje|lze\s+\w*\s*vyvodit|z\s+výchozího\s+textu|ve\s+výchozím\s+textu\s+(je|jsou|uveden)|nejméně|nejvíce|informac', 3),
    Rule(r'tvrzení|text', 0.5),
  ],
};

String lc(String s) => s.toLowerCase();

Map<String, double> score(Map<String, List<Rule>> rules, String main, String ctx, {double ctxW = 0.4}) {
  final res = <String, double>{};
  for (final e in rules.entries) {
    double sc = 0;
    for (final r in e.value) {
      sc += r.w * r.re.allMatches(main).length.clamp(0, 3);
      if (ctx.isNotEmpty) sc += ctxW * r.w * r.re.allMatches(ctx).length.clamp(0, 3);
    }
    if (sc > 0) res[e.key] = sc;
  }
  return res;
}

List<String> pick(Map<String, double> sc, String fallback) {
  if (sc.isEmpty) return [fallback];
  final s = sc.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  if (s.first.value < 1.5) return [fallback];
  final out = [s.first.key];
  if (s.length > 1 && s[1].value >= 0.75 * s.first.value && s[1].value >= 3) out.add(s[1].key);
  return out;
}

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Použití: dart run tools/tag_tasks.dart <složka s *-test.txt>');
    exit(2);
  }
  final textDir = args[0];
  final catFile = File('assets/catalog.json');
  final cat = jsonDecode(catFile.readAsStringSync()) as Map<String, dynamic>;
  final topicIds = ((jsonDecode(File('assets/topics.json').readAsStringSync()) as Map)['topics'] as List)
      .map((e) => e['id'] as String)
      .toSet();
  final review = StringBuffer();
  final testTags = <String, List<String>>{};
  final counts = <String, int>{};

  for (final t in (cat['tests'] as List).cast<Map<String, dynamic>>()) {
    final id = t['id'] as String;
    final jf = File('assets/tests/$id.json');
    if (!jf.existsSync()) continue;
    final isMath = t['subject'] == 'matematika';
    final isPrij = t['exam'] == 'prijimacky';
    final j = jsonDecode(jf.readAsStringSync()) as Map<String, dynamic>;
    final tasks = (j['tasks'] as List).cast<Map<String, dynamic>>();

    // --- segmentace textu zadání podle čísel úloh ---
    final seg = <int, String>{};
    final pages = <String, int>{...?pageOverrides[id]};
    final ctx = <int, String>{};
    final tf = File('$textDir/$id-test.txt');
    if (tf.existsSync()) {
      final raw = tf.readAsLinesSync();
      // strana PDF každého řádku (pdftotext odděluje strany znakem \f)
      final rawPage = <int>[];
      var pg = 1;
      for (final l in raw) {
        pg += '\f'.allMatches(l).length;
        rawPage.add(pg);
      }
      final cut = raw.indexWhere((l) => l.contains('NEOTVÍREJTE'));
      final skip = RegExp(r'Předmětem autorských|Veřejně nepřístupná|TESTOVÝ SEŠIT|^\s*(max\.\s*)?\d+\s*bod[yů]?\s*$');
      final lines = <String>[];
      final linePage = <int>[];
      for (var i = cut + 1; i < raw.length; i++) {
        if (skip.hasMatch(raw[i])) continue;
        lines.add(raw[i]);
        linePage.add(rawPage[i]);
      }
      final mains = <int>[];
      for (final task in tasks) {
        final n = int.tryParse((task['id'] as String).split('.').first);
        if (n != null && !mains.contains(n)) mains.add(n);
      }
      final starts = <int, int>{};
      var pos = 0;
      for (final n in mains) {
        final re = RegExp('^\\s{0,5}$n(\\s*\$|\\s{2,}\\S|\\s+[A-ZÁ-Ž„(]|\\.1\\s)');
        for (var i = pos; i < lines.length; i++) {
          if (re.hasMatch(lines[i]) && !lines[i].contains(RegExp('Základní informace|Pravidla správného'))) {
            starts[n] = i;
            pages.putIfAbsent('$n', () => linePage[i]); // ruční strana má přednost
            pos = i + 1;
            break;
          }
        }
      }
      final keys = starts.keys.toList()..sort();
      for (var k = 0; k < keys.length; k++) {
        final a = starts[keys[k]]!;
        final b = k + 1 < keys.length ? starts[keys[k + 1]]! : (a + 40).clamp(0, lines.length);
        final buf = StringBuffer();
        for (var i = a; i < b; i++) {
          if (lines[i].contains('VÝCHOZÍ TEXT')) break;
          buf.writeln(lines[i]);
        }
        seg[keys[k]] = buf.toString();
      }
      // výchozí texty „K ÚLOZE n“ / „K ÚLOHÁM a–b“
      final hdr = RegExp(r'VÝCHOZÍ TEXT.*K ÚLO(?:ZE|HÁM)\s+(\d+)(?:\s*[–-]\s*(\d+))?');
      for (var i = 0; i < lines.length; i++) {
        final m = hdr.firstMatch(lines[i]);
        if (m == null) continue;
        final a = int.parse(m.group(1)!);
        final b = int.tryParse(m.group(2) ?? '') ?? a;
        final end = starts[a] ?? (i + 30).clamp(0, lines.length);
        final text = lines.sublist(i + 1, end > i + 1 ? end : i + 1).join('\n');
        for (var n = a; n <= b; n++) {
          ctx[n] = text;
        }
      }
    }

    // --- klasifikace po hlavních úlohách ---
    final tagsByMain = <String, List<String>>{};
    for (final task in tasks) {
      final main = (task['id'] as String).split('.').first;
      if (tagsByMain.containsKey(main)) continue;
      final n = int.tryParse(main) ?? -1;
      final own = StringBuffer();
      for (final x in tasks.where((x) => (x['id'] as String).split('.').first == main)) {
        own
          ..writeln(x['text'] ?? '')
          ..writeln(((x['options'] as List?) ?? []).join('\n'))
          ..writeln(((x['items'] as List?) ?? []).map((e) => e['text'] ?? '').join('\n'));
      }
      final mainText = lc('${seg[n] ?? ''}\n$own');
      List<String> tags;
      final ov = overrides['$id/$main'];
      if (ov != null) {
        tags = ov;
      } else if (isMath) {
        final rules = Map.of(mathRules);
        if (isPrij) rules.removeWhere((k, _) => maturitaOnly.contains(k));
        final sc = score(rules, mainText, lc(ctx[n] ?? ''));
        // konstrukce přebíjí vše ostatní
        final graph = mainText.contains('graf') && mainText.contains('funkc');
        if (graph) sc.remove('konstrukce');
        tags = (sc['konstrukce'] ?? 0) >= 6 ? ['konstrukce'] : pick(sc, (ctx[n] ?? '').length > 80 ? 'slovni' : 'cisla');
      } else {
        tags = pick(score(czRules, mainText, ''), 'porozumeni');
      }
      for (final tg in tags) {
        if (!topicIds.contains(tg)) throw 'Neznámé téma $tg';
        counts['${t['exam']}/${t['subject']}/$tg'] = (counts['${t['exam']}/${t['subject']}/$tg'] ?? 0) + 1;
      }
      tagsByMain[main] = tags;
      final stem = (seg[n] ?? own.toString()).replaceAll(RegExp(r'\s+'), ' ').trim();
      review.writeln('$id\t$main\t${tags.join(',')}\t${stem.length > 110 ? stem.substring(0, 110) : stem}');
    }

    // --- zápis do JSON testu (řádek = úloha) ---
    final lines = jf.readAsLinesSync();
    var edited = 0;
    final out = <String>[];
    for (final l in lines) {
      final m = RegExp(r'^(\s*\{"id":"([^"]+)")(,"tags":\[[^\]]*\])?(,"page":\d+)?,').firstMatch(l);
      if (m == null) {
        out.add(l);
        continue;
      }
      final main = m.group(2)!.split('.').first;
      final tags = tagsByMain[main] ?? const [];
      final page = pages[main];
      out.add('${m.group(1)},"tags":${jsonEncode(tags)}${page == null ? '' : ',"page":$page'},${l.substring(m.end)}');
      edited++;
    }
    if (edited != tasks.length) stderr.writeln('POZOR $id: upraveno $edited řádků z ${tasks.length} úloh');
    jf.writeAsStringSync('${out.join('\n')}\n');
    final all = <String>[];
    for (final v in tagsByMain.values) {
      for (final x in v) {
        if (!all.contains(x)) all.add(x);
      }
    }
    testTags[id] = all;
  }

  // --- souhrnné tagy v katalogu ---
  final cl = catFile.readAsLinesSync();
  for (var i = 0; i < cl.length; i++) {
    final m = RegExp(r'^(\s*\{"id":"([^"]+)")(,"tags":\[[^\]]*\])?,').firstMatch(cl[i]);
    if (m == null || !testTags.containsKey(m.group(2))) continue;
    cl[i] = '${m.group(1)},"tags":${jsonEncode(testTags[m.group(2)])},${cl[i].substring(m.end)}';
  }
  catFile.writeAsStringSync('${cl.join('\n')}\n');

  File('tools/tags_review.txt').writeAsStringSync(review.toString());
  final keys = counts.keys.toList()..sort();
  for (final k in keys) {
    stdout.writeln('$k\t${counts[k]}');
  }
}
