// Otázky „autor k dílu“ pro kontrolu proti podvádění (maturitní četba).
import 'dart:math';

const Map<String, String> kWorks = {
  'Máj': 'Karel Hynek Mácha',
  'Kytice': 'Karel Jaromír Erben',
  'Babička': 'Božena Němcová',
  'R.U.R.': 'Karel Čapek',
  'Bílá nemoc': 'Karel Čapek',
  'Krysař': 'Viktor Dyk',
  'Osudy dobrého vojáka Švejka za světové války': 'Jaroslav Hašek',
  'Spalovač mrtvol': 'Ladislav Fuks',
  'Saturnin': 'Zdeněk Jirotka',
  'Obsluhoval jsem anglického krále': 'Bohumil Hrabal',
  'Žert': 'Milan Kundera',
  'Audience': 'Václav Havel',
  'Romeo, Julie a tma': 'Jan Otčenášek',
  'Petrolejové lampy': 'Jaroslav Havlíček',
  'Maryša': 'Alois a Vilém Mrštíkové',
  'Romeo a Julie': 'William Shakespeare',
  'Hamlet': 'William Shakespeare',
  'Lakomec': 'Molière',
  'Malý princ': 'Antoine de Saint-Exupéry',
  '1984': 'George Orwell',
  'Farma zvířat': 'George Orwell',
  'Proměna': 'Franz Kafka',
  'Na západní frontě klid': 'Erich Maria Remarque',
  'Stařec a moře': 'Ernest Hemingway',
  'Jméno růže': 'Umberto Eco',
  'Bídníci': 'Victor Hugo',
  'Zločin a trest': 'Fjodor Michajlovič Dostojevskij',
  'Velký Gatsby': 'Francis Scott Fitzgerald',
  'O myších a lidech': 'John Steinbeck',
  'Kdo chytá v žitě': 'Jerome David Salinger',
};

class AuthorQuestion {
  final String work;
  final String correct;
  final List<String> options;
  AuthorQuestion(this.work, this.correct, this.options);
}

AuthorQuestion randomAuthorQuestion([Random? rnd]) {
  final r = rnd ?? Random();
  final works = kWorks.keys.toList();
  final work = works[r.nextInt(works.length)];
  final correct = kWorks[work]!;
  final others = kWorks.values.toSet().where((a) => a != correct).toList()..shuffle(r);
  final opts = [correct, ...others.take(3)]..shuffle(r);
  return AuthorQuestion(work, correct, opts);
}
