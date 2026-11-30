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
| Videa s časem (bez vložení do aplikace) | `url_launcher` → YouTube aplikace / prohlížeč s `&t=…s` |
| Sdílení | `mailto:` s předvyplněným e-mailem a odkazem na GitHub Releases |
| Tisk Wi-Fi / LAN | vlastní IPP klient (port 631) + RAW 9100 + vyhledání v síti |
| Tisk Bluetooth | Android: vyhledání (`flutter_blue_plus`) a tisk přes tiskovou službu systému; Windows: tiskárna spárovaná v systému |
| Systémový tisk / náhled | `printing` + `pdf` |
| Fotoaparát + OCR (jen Android) | `image_picker` + Google ML Kit (offline) + editovatelný záložní formulář |
| Hudba | YouTube odkazy (otevřou se před startem časomíry) nebo vlastní audio soubor ve smyčce (`audioplayers`) |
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
powershell -ExecutionPolicy Bypass -File scripts\build_windows.ps1  # → dist\PripravaNaTesty-Windows.zip (+ .exe)
powershell -ExecutionPolicy Bypass -File scripts\build_android.ps1  # → dist\PripravaNaTesty.apk
```

Spuštění při vývoji: `flutter run -d windows` nebo `flutter run` (připojený telefon).

**Bez lokálních nástrojů:** nahraj projekt do repozitáře na GitHubu a pushni tag
(`git tag v1.0.0; git push --tags`). Workflow `.github/workflows/build.yml` sestaví
APK i Windows ZIP a založí Release. Na stránku `…/releases/latest` vede ikona
sdílení; adresu nastav v `lib/config.dart` (`kDownloadPageUrl`).

## Jak aplikace funguje

- **Hlavní stránka:** bloky *Přijímačky* a *Maturita* → *Čeština / Matematika* → roky
  → termíny s tlačítky **Procvičit** a **Přidat do tiskové fronty**. U vypracovaných
  testů se zobrazuje nejlepší skóre a ikona resetu, která vynuluje jen lokálně uložené
  skóre. Dole jsou odkazy na kanály (Marek Valášek, Tomáš Chabada, Todáš) a praktické
  informace k testům.
- **Horní lišta:** časomíra (čas navíc po 5 min a hudba), tiskárny (Wi-Fi/LAN/Bluetooth),
  tisk fronty (popup s přepínačem *s řešením* u každého testu a jedním celkovým),
  fotoaparát (jen Android) a sdílení e-mailem.
- **Procvičit:** zadání v PDF (stáhne se a uloží do cache) a vedle něj odpovědi. Mezi
  úlohami lze volně přepínat. U každé úlohy je odkaz na videořešení s časem. Časomíru lze
  během testu posunout o ±5 až 30 min. Pod 15 s se ukáže velký závěrečný odpočet a po něm
  automatické vyhodnocení. Tlačítkem **Vyhodnotit** lze test ukončit kdykoli. Nejlepší
  skóre se uloží.
- **Kontrola proti podvádění:** když aplikaci opustíš na déle než 30 s, časomíra se
  zastaví, přijde oznámení a po návratu se ukáže „Jestlipak nám tu někdo nepodvádí“.
  Pokračovat jde až po správném určení autora díla.
- **Záznamový arch (Android):** vyfotíš arch, OCR předvyplní odpovědi a ty je
  zkontroluješ. Pak se zobrazí body u každé úlohy, chyby červeně s křížkem a PDF protokol
  k tisku.

## Data testů

- `assets/catalog.json`: seznam testů (rok, termín, odkazy na PDF zadání, klíče a archu,
  časový limit).
- `assets/tests/<id>.json`: úlohy, správné odpovědi, body, dílčí bodování a časy ve
  videích. Bez tohoto souboru aplikace jede v záložním režimu: zadání plus časomíra a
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

- **YouTube hudba:** YouTube neumožňuje přehrávat zvuk mimo vlastní přehrávač. Odkaz se
  proto otevře před startem časomíry. Na Androidu hraje na pozadí jen s YouTube Premium.
  Spolehlivá varianta je *vlastní audio soubor*.
- **Bluetooth tisk:** běžné tiskárny přes Bluetooth přímo PDF nepřijmou. Úloha jde přes
  tiskovou službu systému (Android: aplikace výrobce nebo Mopria; Windows: spárovaná
  tiskárna).
- **OCR:** spolehlivě čte čitelně psaná čísla a písmena. Zakřížkovaná políčka a horší
  rukopis je potřeba ve formuláři zkontrolovat.
- **Potlačení oznámení** vyžaduje jednorázové povolení přístupu k režimu Nerušit. Na
  Windows ho aplikace řídit nemůže.
- Časové limity v `catalog.json` (`defaults`) ověř pro daný ročník. Pro maturitu se
  mohou měnit.
