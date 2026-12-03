---
name: video-timestamps
description: Dohledá videořešení CELÝCH testů (YouTube – Marek Valášek, Tomáš Chabada) podle roku, termínu a typu zkoušky a zapíše je do assets/catalog.json (pole videos). Použij, když uživatel chce doplnit/opravit odkazy na videořešení nebo přidat video k novému testu.
---

# Videořešení celých testů

Aplikace ukazuje po vyhodnocení vpravo nahoře jen odkaz(y) na video celého testu
(žádné stopáže jednotlivých úloh). Když existuje verze od Marka i od Tomáše, uloží se obě.

Data: `assets/catalog.json`, u testu pole
```json
"videos": [ { "url": "https://www.youtube.com/watch?v=XXXX", "channel": "Marek Valášek" } ]
```
Bez `videos` aplikace nabídne vyhledávání na kanálu podle roku a termínu.

## Postup

1. Kanály: `@marekvalasek7251` (záložky *Videos* i *Live* – celé testy bývají livestreamy
   kolem 50 min, např. „PŘIJÍMAČKY NA SŠ Z MATIKY - JARO 2023 - 1. TERMÍN - ŘEŠENÍ 🔴“,
   „Přijímací zkoušky z matiky na střední školy 2020 - řešení“; na stejném kanálu jsou
   i ČJ maturity s Tomášem Ficzou) a `@TomasChabada` (většinou krátká videa po úlohách –
   ta se nepoužívají).
2. Párování: rok + „1. termín“ → `-1r`, „2. termín“ → `-2r`, náhradní → `-1n/-2n`,
   jaro/podzim u maturit. Přeskoč 6/8letá gymnázia a rozšiřující matematiku (pokud ji katalog nemá).
3. Ověř název přes `https://www.youtube.com/oembed?format=json&url=<URL>`.
4. Zapiš do `catalog.json` (jeden test = jeden řádek) a znovu sestav aplikaci.
