# Příprava na testy – přijímačky a maturita (ČJ, M)

Aplikace pro **Android 12+** a **Windows (.exe)** na procvičování didaktických testů
CERMAT. Bez registrace, všechna data (čas navíc, tisková fronta, tiskárny, nejlepší
skóre, hudba) se ukládají jen lokálně v zařízení.

## Zvolený stack

**Flutter 3.24+ (Dart 3)**: jeden kód pro Android i Windows. Android má nativní
doplněk v Kotlinu (režim Nerušit a oznámení).

| Funkce | Řešení |
|---|---|
| Lokální úložiště | `shared_preferences` |
| Videořešení celého testu (bez vložení do aplikace) | `url_launcher` → YouTube aplikace / prohlížeč; odkazy v `catalog.json` (`videos`) |
| Sdílení | `mailto:` s předvyplněným e-mailem a odkazem na GitHub Releases |
| Tisk Wi-Fi / LAN | vlastní IPP klient (port 631) + RAW 9100 + vyhledání v síti |
| Tisk Bluetooth | Android: vyhledání (`flutter_blue_plus`) a tisk přes tiskovou službu systému; Windows: tiskárna spárovaná v systému |
| Systémový tisk / náhled | `printing` + `pdf` |
| Rozsvícený displej během testu | `wakelock_plus` (obnoví se po návratu do aplikace) |
| Ruch třídy | přibalené MP3 ve smyčce (`audioplayers`), startuje s testem, ztlumení ikonou reproduktoru |
| Potlačení oznámení | Android `NotificationManager` (režim Nerušit, uživatel jednou povolí) |

**Doporučené IDE:** VS Code s rozšířením *Flutter* (lehčí) nebo Android Studio
(obsahuje i Android SDK a emulátor).

## Instalace nástrojů (jednorázově)

1. **Flutter SDK**: https://docs.flutter.dev/get-started/install/windows, rozbalit
   např. do `C:\src\flutter` a přidat `C:\src\flutter\bin` do PATH.
2. **Pro .exe:** Visual Studio 2022 (Community nebo Build Tools) s úlohou
   *Desktop development with C++*.
3. **Pro Android:** Android Studio (SDK, platform-tools) a pak
   `flutter doctor --android-licenses`.
4. Kontrola: `flutter doctor`.

## Sestavení

```powershell
cd C:\Users\vojte\Documents\DMP\Aplikace
powershell -ExecutionPolicy Bypass -File scripts\setup.ps1          # jednou: vygeneruje android/ a windows/
powershell -ExecutionPolicy Bypass -File scripts\build_windows.ps1  # → dist\PripravaNaTesty-Setup.exe (instalátor, Inno Setup 6) + přenosný ZIP
powershell -ExecutionPolicy Bypass -File scripts\build_android.ps1  # → dist\PripravaNaTesty.apk
```

Spuštění při vývoji: `flutter run -d windows` nebo `flutter run` (připojený telefon).

**Bez lokálních nástrojů:** nahraj projekt do repozitáře na GitHubu a pushni tag
(`git tag v1.0.0; git push --tags`). Workflow `.github/workflows/build.yml` sestaví
APK i Windows instalátor (PripravaNaTesty-Setup.exe) a založí Release. Na stránku `…/releases/latest` vede ikona
sdílení; adresu nastav v `lib/config.dart` (`kDownloadPageUrl`).

## Jak aplikace funguje

- **Hlavní stránka:** bloky *Přijímačky* a *Maturita* → *Čeština / Matematika* → roky
  → termíny s tlačítky **Procvičit** a **Přidat do tiskové fronty**. U vypracovaných
  testů se zobrazuje nejlepší skóre a ikona resetu, která vynuluje jen lokálně uložené
  skóre. Pod bloky je vyhledávání testů podle kódu z 1. strany PDF (např. C9PAD25C0T01),
  roku, termínu a typu úlohy (např. *nerovnice*, *směsi*). Pod ním je blok **Co ti nejde –
  slabá témata**: typové úlohy s úspěšností pod 60 %, seřazené podle **dopadu na body**
  (= průměrné body tématu v jednom testu × (1 − úspěšnost)), s odkazem na videa a na řešené
  úlohy daného typu ve všech testech. *Všechna témata* ukáže přehled i bez vyplněných testů.
  Dole jsou odkazy na kanály (Marek Valášek, Tomáš Chabada, Todáš) a praktické
  informace k testům.
- **Horní lišta:** čas navíc (po 5 min), tiskárny (Wi-Fi/LAN/Bluetooth),
  tisk fronty (popup s přepínačem *s řešením* u každého testu a jedním celkovým),
  a sdílení e-mailem.
- **Procvičit:** zadání v PDF (stáhne se a uloží do cache) a vedle něj odpovědi. Mezi
  úlohami lze volně přepínat. Displej zůstává rozsvícený. Časomíru lze
  během testu posunout o ±5 až 30 min. Pod 15 s se ukáže velký závěrečný odpočet a po něm
  automatické vyhodnocení. Tlačítkem **Vyhodnotit** lze test ukončit kdykoli. Nejlepší
  skóre se uloží.
- **Kontrola proti podvádění:** když aplikaci opustíš na déle než 30 s, časomíra se
  zastaví, přijde oznámení a po návratu se ukáže „Jestlipak nám tu někdo nepodvádí“.
  Pokračovat jde až po správném určení autora díla.
- **Vyhodnocení:** body u každé úlohy, chyby červeně s křížkem, u úlohy štítek typové úlohy
  (klik → videa a další úlohy stejného typu). Body po úlohách z posledního pokusu se ukládají
  pro výpočet slabých témat. Vpravo
  nahoře je odkaz na videořešení celého testu (Marek Valášek; u ČJ maturit 2021–2022
  Tomáš Ficza na stejném kanálu) a ikona PDF s oficiálním řešením.

## Data testů

- `assets/topics.json`: typové úlohy (tagy) – id, předmět, název, dotaz pro hledání videí,
  volitelně ručně vybraná videa. Úlohy v `assets/tests/<id>.json` mají pole `tags`, testy
  v katalogu souhrnné `tags`. Generuje je `dart run tools/tag_tasks.dart <složka s texty PDF>`
  (klíčová slova; ruční výjimky v mapě `overrides`, přehled ke kontrole v `tools/tags_review.txt`).

- `assets/catalog.json`: seznam testů (rok, termín, odkazy na PDF zadání, klíče a archu,
  časový limit).
- `assets/tests/<id>.json`: úlohy, správné odpovědi, body, dílčí bodování a znění úloh. Bez tohoto souboru aplikace jede v záložním režimu: zadání plus časomíra a
  body si zapíšeš podle oficiálního klíče.
- `assets/tests/demo-prij-m.json`: ukázkový test s vlastními úlohami. Ukazuje všechny
  typy úloh a automatické hodnocení.

### Doplnění dalších testů (Python 3.10+)

```powershell
pip install anthropic yt-dlp
python tools\crawl_catalog.py --from 2017 --to 2026 --write    # odkazy na PDF z webů
python tools\import_key.py --all                                # klíče z PDF → JSON (Claude)
python tools\video_timestamps.py --test prij-m-2024-1r --search "@marekvalasek7251 přijímačky matematika 2024 1. řádný"
```

`import_key.py` a `video_timestamps.py` používají Claude API (`claude-opus-5-5`, se
zapnutou serverovou zálohou modelu při odmítnutí). Je potřeba `ANTHROPIC_API_KEY`.
Postup pro časové značky je popsaný i jako skill pro Claude Code:
`.claude/skills/video-timestamps/SKILL.md`.

## Známá omezení

- **Bluetooth tisk:** běžné tiskárny přes Bluetooth přímo PDF nepřijmou. Úloha jde přes
  tiskovou službu systému (Android: aplikace výrobce nebo Mopria; Windows: spárovaná
  tiskárna).
- **Potlačení oznámení** vyžaduje jednorázové povolení přístupu k režimu Nerušit. Na
  Windows ho aplikace řídit nemůže.
- Časové limity v `catalog.json` (`defaults`) ověř pro daný ročník. Pro maturitu se
  mohou měnit.
