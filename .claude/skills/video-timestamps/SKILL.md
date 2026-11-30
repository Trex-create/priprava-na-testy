---
name: video-timestamps
description: Najde ve videorozborech testů (YouTube – Marek Valášek, Tomáš Chabada) časy začátku řešení jednotlivých úloh a zapíše je do assets/tests/<id>.json. Použij, když uživatel chce doplnit/opravit odkazy na videa k úlohám, přidat videa k novému testu nebo zkontrolovat časové značky.
---

# Časové značky úloh ve videorozborech

Data aplikace: `assets/tests/<id>.json` → u testu `video.url`, u každé úlohy `videoT` (sekundy).
Aplikace z nich skládá odkaz `…watch?v=ID&t=<videoT>s`, který otevře YouTube aplikaci nebo prohlížeč přesně na začátku řešení.

## Postup

1. **Ověř, že test má data úloh.** Pokud `assets/tests/<id>.json` chybí, nejdřív spusť
   `python tools/import_key.py --test <id>` (Claude přečte PDF klíče).
2. **Najdi video.** Priorita kanálů: matematika → Marek Valášek (`@marekvalasek7251`), čeština → Tomáš Chabada (`@TomasChabada`).
   Když existují obě verze, vyber tu, která má **kapitoly** (časy úloh v popisu) – tam je přesný čas nejsnáz dohledatelný.
   Hledání: `--search "@marekvalasek7251 přijímačky matematika 2024 1. řádný termín"`.
3. **Spusť nástroj:**
   ```
   python tools/video_timestamps.py --test <id> --video <URL>   # nebo --search "<dotaz>"
   ```
   Vrstvy: kapitoly videa → regexy v českých titulcích → Claude (`claude-opus-5-5`, strukturovaný JSON výstup)
   nad přepisem s časy. Bez API klíče použij `--no-ai`.
4. **Zkontroluj výstup.** Časy musí růst s pořadím úloh. Podúlohy (`5.1`) dědí čas úlohy `5`.
   U pochybných časů otevři `URL&t=<s>s` a ověř. Ruční oprava = upravit `videoT` v JSON.
5. Po změně dat aplikaci znovu sestav (`scripts/build_windows.ps1`, `scripts/build_android.ps1`).

## Formát

```json
{ "video": { "url": "https://www.youtube.com/watch?v=XXXX", "channel": "Marek Valášek" },
  "tasks": [ { "id": "1", "videoT": 95, ... }, { "id": "2", "videoT": 210, "videoUrl": "…jiné video…" } ] }
```
`videoUrl` u úlohy přepíše video testu (když je úloha rozebraná v jiném videu).
Bez `video.url` aplikace otevře vyhledávání na kanálu podle roku, termínu a čísla úlohy.
