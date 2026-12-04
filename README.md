# Příprava na testy – přijímačky a maturita (ČJ, M)

Aplikace pro **Android 12+** a **Windows** na procvičování didaktických testů CERMAT
(jednotná přijímací zkouška a maturita z češtiny a matematiky). Bez registrace – všechna
data (výsledky, čas navíc, tisková fronta, tiskárny) zůstávají jen v zařízení.

## Stažení a instalace

Na stránce [Releases](https://github.com/Trex-create/priprava-na-testy/releases/latest)
jsou v části **Assets** dva soubory:

| Soubor | Zařízení | Instalace |
|---|---|---|
| `PripravaNaTesty.apk` | Android 12+ | Otevři soubor v telefonu a potvrď instalaci (jednou je potřeba povolit instalaci z tohoto zdroje). |
| `PripravaNaTesty-Setup.exe` | Windows 10/11 (64bit) | Spusť a projdi průvodce. Instaluje se jen pro tvůj účet, bez práv správce, se zástupcem v nabídce Start (a volitelně na ploše). Odinstalace: Nastavení → Aplikace. |

Instalátor není digitálně podepsaný, takže Windows SmartScreen může ukázat „Neznámý
vydavatel“ – pokračuj přes *Další informace → Přesto spustit*. Odinstalace ani aktualizace
nemaže uložené výsledky.

## Co aplikace umí

- **Hlavní stránka**
  - Bloky *Přijímačky* a *Maturita* → *Čeština / Matematika* → roky → termíny s tlačítky
    **Procvičit** a **Přidat do tiskové fronty**. U každého předmětu je průměr nejlepších
    výsledků, u testu nejlepší skóre a ikona pro jeho vynulování.
  - **Vyhledávání** testů podle kódu z 1. strany PDF (např. `C9PAD25C0T01`), roku, termínu
    a typu úlohy (např. *nerovnice*, *směsi*); u typu úlohy nabídne rovnou jeho stránku.
  - **Co ti nejde – slabá témata:** typové úlohy s úspěšností pod 60 %, seřazené podle
    **dopadu na body** (viz níže). Klik na téma otevře jeho stránku. *Všechna témata*
    ukáže přehled i bez vyplněných testů.
  - Odkazy na kanály (Marek Valášek, Tomáš Chabada, Todáš) a praktické informace k testům.
- **Horní lišta:** čas navíc (po 5 min, např. pro PUP), tiskárny, tisk fronty (u každého
  testu přepínač *s řešením*) a sdílení odkazu na stažení e-mailem.
- **Procvičit test:** zadání v PDF (stáhne se a uloží do cache) a vedle něj záznamový arch.
  Časomíra podle skutečného limitu (+ čas navíc, lze ji posunout o ±5 až 30 min), závěrečný
  odpočet a automatické vyhodnocení. Ruch třídy (ztlumení ikonou reproduktoru), displej
  zůstává rozsvícený, na Androidu se potlačí oznámení. Na PC kolečko myši jen posouvá
  zadání (bez zoomu).
- **Kontrola proti podvádění:** po opuštění aplikace na déle než 30 s se test pozastaví,
  přijde oznámení a pokračovat jde až po správném určení autora díla.
- **Vyhodnocení:** body u každé úlohy, chyby červeně, u úlohy štítek typové úlohy. Vpravo
  nahoře videořešení celého testu (Marek Valášek; u ČJ maturit 2021–2022 Tomáš Ficza)
  a PDF s oficiálním řešením. Když video k testu není, ikona vyhledá řešení na kanálu.
- **Typová úloha (téma):** úspěšnost, dopad na body, videa (hledání na kanálech
  a na YouTube) a seznam řešených úloh tohoto typu ve všech testech s PDF řešením.
  **Procvičit jen tento typ úloh** projde úlohy daného typu test po testu – bez časomíry,
  zadání se samo posune na stranu s úlohou; nejdřív nevyzkoušené, pak nejslabší.
- **Tisk:** síťové tiskárny přes Wi-Fi/LAN (vyhledání v síti nebo ruční IP; IPP 631
  a RAW 9100), na Windows i tiskárny nainstalované v systému. Bez uložené tiskárny se
  otevře systémový dialog tisku (Android: tiskové služby Mopria / výrobce tiskárny).

### Dopad na body

Pro každou zkoušku, předmět a typ úlohy:

- *body tématu na test* = součet bodů úloh s tímto tagem ve všech testech / počet testů
  (úloha se dvěma tagy dává každému polovinu),
- *úspěšnost* = získané / možné body v úlohách s tagem z posledního vyhodnocení každého
  testu (ručně hodnocené konstrukce jen když si je ohodnotíš),
- **dopad = body tématu na test × (1 − úspěšnost)** – kolik bodů průměrně získáš v jednom
  testu navíc, když se tento typ úlohy naučíš.

Slabé téma = aspoň 2 vyzkoušené body, úspěšnost pod 60 % a dopad aspoň 0,3 bodu.

## Technické řešení

**Flutter (Dart 3)** – jeden kód pro Android i Windows. Android má nativní doplněk
v Kotlinu (režim Nerušit a oznámení).

| Funkce | Řešení |
|---|---|
| Lokální úložiště | `shared_preferences` (nejlepší skóre, body po úlohách z posledního pokusu, nastavení) |
| Zobrazení PDF | `printing` (rastrování stran) + cache |
| Videa a odkazy | `url_launcher` → YouTube aplikace / prohlížeč |
| Sdílení | `mailto:` s odkazem na GitHub Releases |
| Tisk Wi-Fi / LAN | vlastní IPP klient (port 631) + RAW 9100 + vyhledání v síti |
| Systémový tisk / náhled | `printing` + `pdf` |
| Rozsvícený displej | `wakelock_plus` (obnoví se po návratu do aplikace) |
| Ruch třídy | přibalené MP3 ve smyčce (`audioplayers`) |
| Oznámení / Nerušit | `permission_handler` + Android `NotificationManager` |
| Instalátor pro Windows | Inno Setup 6 (`windows/installer/PripravaNaTesty.iss`) |

## Vývoj a sestavení

Nástroje (jednorázově): Flutter SDK v PATH, pro Windows Visual Studio 2022 s úlohou
*Desktop development with C++* a Inno Setup 6 (`winget install JRSoftware.InnoSetup`),
pro Android Android Studio (SDK) a `flutter doctor --android-licenses`.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\setup.ps1          # jednou: vygeneruje android/ a windows/
powershell -ExecutionPolicy Bypass -File scripts\build_windows.ps1  # → dist\PripravaNaTesty-Setup.exe (+ přenosný ZIP)
powershell -ExecutionPolicy Bypass -File scripts\build_android.ps1  # → dist\PripravaNaTesty.apk
flutter test                                                        # automatické testy
```

Spuštění při vývoji: `flutter run -d windows` nebo `flutter run` (připojený telefon).

**Ikona aplikace** (list testu s fajfkou): `tools\icon.ps1 -OutDir assets\icon` nakreslí
PNG, `dart run flutter_launcher_icons` z nich vytvoří ikony pro Android (včetně adaptivní)
a `windows/runner/resources/app_icon.ico` (používá ho i instalátor).

**V cloudu:** po pushnutí tagu `v*` (např. `git tag v1.1.0; git push --tags`) sestaví
workflow `.github/workflows/build.yml` APK i instalátor a založí Release. Odkaz ze sdílení
vede na `…/releases/latest` (`kDownloadPageUrl` v `lib/config.dart`).

## Data testů

- `assets/catalog.json` – seznam testů: rok, termín, kód testu, odkazy na PDF zadání,
  klíče a archu, videořešení celého testu (`videos`) a souhrnné tagy (`tags`).
- `assets/tests/<id>.json` – úlohy: typ, správné odpovědi, body, dílčí bodování, tagy
  typových úloh (`tags`) a strana PDF (`page`). Bez tohoto souboru jede test v záložním
  režimu (zadání + časomíra, body podle oficiálního klíče).
- `assets/topics.json` – typové úlohy: id, předmět, název, dotaz pro hledání videí,
  volitelně ručně vybraná videa.
- `assets/tests/demo-prij-m.json` – ukázkový test se všemi typy úloh.

### Doplnění dalších testů

```powershell
pip install anthropic
python tools\crawl_catalog.py --from 2017 --to 2026 --write   # odkazy na PDF z webů
python tools\import_key.py --all                               # klíče z PDF → JSON (Claude API, ANTHROPIC_API_KEY)
dart run tools\tag_tasks.dart <složka s texty PDF>             # tagy typových úloh + strany PDF
```

`tag_tasks.dart` čte texty zadání (`pdftotext -layout`, soubory `<id>-test.txt`),
přiřazuje tagy podle klíčových slov a přehled ukládá do `tools/tags_review.txt`; ruční
opravy patří do mapy `overrides` ve skriptu. Videořešení celých testů se doplňují do
`catalog.json` podle skillu `.claude/skills/video-timestamps/SKILL.md`.

## Známá omezení

- **Bluetooth tisk aplikace nepodporuje.** Na Windows lze tisknout na tiskárnu spárovanou
  v systému (záložka *Systémové*), na Androidu jen přes tiskovou službu výrobce tiskárny
  v systémovém dialogu tisku.
- **Tagy typových úloh** jsou přiřazené automaticky podle klíčových slov – u části úloh
  mohou být nepřesné.
- **Potlačení oznámení** vyžaduje jednorázové povolení režimu Nerušit (jen Android).
- Videořešení celého testu chybí u ČJ přijímaček, náhradních termínů a podzimních maturit
  – tam ikona vyhledá řešení na kanálu.
- Časové limity v `catalog.json` (`defaults`) ověř pro daný ročník.
