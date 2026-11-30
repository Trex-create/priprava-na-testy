// Konfigurace aplikace – odkazy, kanály, texty.

/// Stránka ke stažení PC verze. Po vytvoření repozitáře na GitHubu sem
/// doplň svou adresu (stačí změnit jen tento řádek a znovu sestavit).
const String kDownloadPageUrl = 'https://github.com/Trex-create/priprava-na-testy/releases/latest';

const String kAppName = 'Příprava na testy';

class Channel {
  final String name;
  final String url;
  final String about;
  const Channel(this.name, this.url, this.about);
}

const List<Channel> kChannels = [
  Channel('Marek Valášek', 'https://www.youtube.com/@marekvalasek7251', 'Rozbory testů z matematiky'),
  Channel('Tomáš Chabada', 'https://www.youtube.com/@TomasChabada', 'Řešení přijímaček a maturit'),
  Channel('Todáš Přijímačky nanečisto',
      'https://www.youtube.com/@Tod%C3%A1%C5%A1P%C5%99ij%C3%ADma%C4%8Dkynane%C4%8Disto/videos', 'Přijímačky nanečisto'),
];

const String kMusicUrl1 = 'https://www.youtube.com/watch?v=HnVueOWuBCM';
const String kMusicUrl2 = 'https://www.youtube.com/watch?v=gwj4akXIRiE';

/// Práh opuštění aplikace, po kterém se test pozastaví.
const Duration kAwayLimit = Duration(seconds: 30);

/// Závěrečný odpočet.
const int kFinalCountdownSec = 15;

/// Praktické informace k testům zobrazené na hlavní stránce.
const List<String> kExamTips = [
  'Přijímačky (JPZ): čeština 60 min, matematika 70 min, max. 50 bodů za každý test.',
  'Maturita – didaktický test: čeština 75 min, matematika 135 min (rozšiřující 150 min).',
  'Uchazeči s PUP mají navýšený čas podle doporučení poradny – nastav si ho ikonou hodin, volba se uloží.',
  'Do záznamového archu se píše propiskou; u uzavřených úloh se zakřížkuje jedna možnost, oprava = zabarvit a zakřížkovat novou.',
  'Na matematice: rýsovací potřeby, u maturity i tabulky a kalkulačka bez grafického režimu. Na přijímačkách kalkulačka není povolená.',
];
