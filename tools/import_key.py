#!/usr/bin/env python3
"""
import_key.py – z oficiálního PDF klíče (CERMAT) vytvoří assets/tests/<id>.json
s úlohami, správnými odpověďmi, body a pravidly dílčího bodování.

Claude čte PDF přímo (včetně tabulek a naskenovaných stran), výstup je
validovaný JSON podle schématu aplikace. Výsledek vždy zkontroluj – u
otevřených úloh doplň do "accept" další přijatelné tvary odpovědi.

Vyžaduje:  pip install anthropic
           API klíč v ANTHROPIC_API_KEY (nebo přihlášení `ant auth login`)

Příklady:
  python tools/import_key.py --test prij-m-2024-1r            # URL klíče vezme z assets/catalog.json
  python tools/import_key.py --test prij-c-2024-1r --pdf klic.pdf --zadani zadani.pdf
  python tools/import_key.py --all                              # všechny testy s pdfKey a bez dat
"""
from __future__ import annotations

import argparse
import base64
import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "assets" / "catalog.json"
TESTS = ROOT / "assets" / "tests"

ITEM = {
    "type": "object",
    "properties": {"id": {"type": "string"}, "text": {"type": "string"}, "answer": {"type": "string"}},
    "required": ["id", "text", "answer"],
    "additionalProperties": False,
}
TASK = {
    "type": "object",
    "properties": {
        "id": {"type": "string", "description": "číslo úlohy, např. '7' (u skupin bez podčísla)"},
        "type": {"type": "string", "enum": ["number", "text", "words", "choice", "yesno", "match", "numbers", "manual"]},
        "points": {"type": "integer", "description": "max. body za úlohu"},
        "text": {"type": "string", "description": "stručné znění úlohy (max. 1 věta), z PDF zadání pokud je k dispozici"},
        "answer": {"type": "string", "description": "správná odpověď; u choice písmeno; u yesno/match prázdné"},
        "accept": {"type": "array", "items": {"type": "string"}, "description": "další přijatelné tvary odpovědi"},
        "options": {"type": "array", "items": {"type": "string"}, "description": "možnosti 'A) …' u choice/match"},
        "items": {"type": "array", "items": ITEM, "description": "podúlohy yesno/match, id např. '5.1', answer 'ANO'/'NE'/písmeno"},
        "scoring": {
            "type": "array",
            "items": {"type": "array", "items": {"type": "integer"}},
            "description": "dílčí bodování skupiny: [[počet správně, body], …], např. [[4,2],[3,1]]",
        },
        "solution": {"type": "string", "description": "postup / kritéria hodnocení z klíče (u manual povinné)"},
    },
    "required": ["id", "type", "points", "text", "answer", "accept", "options", "items", "scoring", "solution"],
    "additionalProperties": False,
}
SCHEMA = {
    "type": "object",
    "properties": {"tasks": {"type": "array", "items": TASK}, "maxPoints": {"type": "integer"}},
    "required": ["tasks", "maxPoints"],
    "additionalProperties": False,
}

INSTRUCTIONS = """Jsi pečlivý přepisovač klíčů správných řešení českých didaktických testů (CERMAT).
Z přiloženého klíče (a případně zadání) vytvoř seznam VŠECH hodnocených úloh v pořadí testu.

Pravidla:
- type: 'number' (číselný výsledek), 'text' (krátká slovní/výrazová odpověď), 'words' (vypiš slova – answer
  = slova oddělená čárkou, points = max, za každou chybu −1 b.), 'choice' (výběr jedné z A–E),
  'yesno' (svazek ANO/NE), 'match' (přiřazovací úloha), 'manual' (konstrukce, slohová práce, úlohy
  s postupem, které nejde automaticky porovnat).
- U 'yesno' a 'match' dej podúlohy do items (id '12.1', '12.2'…) a pravidlo dílčích bodů do scoring
  přesně podle klíče (např. 4 správně = 2 b., 3 správně = 1 b. → [[4,2],[3,1]]). points = maximum.
- U 'number'/'text' dej do accept rovnocenné zápisy uvedené v klíči (zlomek/desetinné číslo, s jednotkou…).
- U úloh, kde klíč hodnotí postup nebo dává více bodů za části řešení, použij 'manual' a do solution
  napiš stručná kritéria.
- Nic nevymýšlej. Co v klíči není čitelné, označ v solution textem 'NEČITELNÉ – doplnit ručně'.
- maxPoints = celkový maximální počet bodů testu podle klíče."""


def load_pdf(src: str) -> bytes:
    if src.startswith("http"):
        req = urllib.request.Request(src, headers={"User-Agent": "Mozilla/5.0 (test-prep-key-import)"})
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.read()
    return Path(src).read_bytes()


def doc_block(data: bytes, title: str) -> dict:
    return {
        "type": "document",
        "source": {"type": "base64", "media_type": "application/pdf", "data": base64.standard_b64encode(data).decode()},
        "title": title,
    }


def extract(key_pdf: bytes, zadani_pdf: bytes | None) -> dict:
    import anthropic

    content = [doc_block(key_pdf, "Klíč správných řešení")]
    if zadani_pdf:
        content.append(doc_block(zadani_pdf, "Zadání testu"))
    content.append({"type": "text", "text": INSTRUCTIONS})
    client = anthropic.Anthropic()
    with client.beta.messages.stream(
        model="claude-opus-5-5",
        max_tokens=64000,
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
        output_config={"effort": "high", "format": {"type": "json_schema", "schema": SCHEMA}},
        messages=[{"role": "user", "content": content}],
    ) as stream:
        msg = stream.get_final_message()
    if msg.stop_reason == "refusal":
        raise RuntimeError("Model požadavek odmítl.")
    if msg.stop_reason == "max_tokens":
        raise RuntimeError("Odpověď byla useknutá (max_tokens).")
    return json.loads("".join(b.text for b in msg.content if b.type == "text"))


def clean(task: dict) -> dict:
    """Odstraní prázdná pole, ať jsou data v aplikaci přehledná."""
    out = {k: v for k, v in task.items() if v not in ("", [], None)}
    out.setdefault("text", "")
    return out


def import_one(test: dict, pdf: str | None, zadani: str | None, force: bool) -> None:
    dest = TESTS / f"{test['id']}.json"
    if dest.exists() and not force:
        print(f"= {test['id']}: už existuje (použij --force)")
        return
    key_src = pdf or test.get("pdfKey")
    if not key_src:
        print(f"! {test['id']}: v katalogu chybí pdfKey a nebyl zadán --pdf")
        return
    zad_src = zadani or test.get("pdfTest")
    print(f"→ {test['id']}: čtu klíč {key_src}")
    data = extract(load_pdf(key_src), load_pdf(zad_src) if zad_src else None)
    tasks = [clean(t) for t in data["tasks"]]
    total = sum(t["points"] for t in tasks)
    payload = {
        "testId": test["id"],
        "source": f"Klíč: {key_src}",
        "video": None,
        "tasks": tasks,
    }
    dest.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    flag = "" if total == data["maxPoints"] else f"  ⚠ součet bodů {total} ≠ maxPoints {data['maxPoints']} – zkontroluj!"
    print(f"✓ {dest.name}: {len(tasks)} úloh, {total} b.{flag}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--test", help="id testu z assets/catalog.json")
    ap.add_argument("--all", action="store_true", help="všechny testy s pdfKey, které ještě nemají data")
    ap.add_argument("--pdf", help="cesta/URL PDF klíče (jinak z katalogu)")
    ap.add_argument("--zadani", help="cesta/URL PDF zadání (pro znění úloh)")
    ap.add_argument("--force", action="store_true", help="přepsat existující soubor")
    a = ap.parse_args()

    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    tests = {t["id"]: t for t in cat["tests"]}
    if a.all:
        for t in tests.values():
            if t.get("pdfKey"):
                try:
                    import_one(t, None, None, a.force)
                except Exception as e:  # noqa: BLE001 – pokračuj dalším testem
                    print(f"! {t['id']}: {e}")
    elif a.test:
        if a.test not in tests:
            sys.exit(f"Test {a.test} není v katalogu.")
        import_one(tests[a.test], a.pdf, a.zadani, a.force)
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
