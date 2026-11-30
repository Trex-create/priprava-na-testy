#!/usr/bin/env python3
"""
crawl_catalog.py – projde zdrojové weby a doplní do assets/catalog.json
odkazy na PDF zadání / klíče / záznamové archy pro další roky.

Zdroje:
  https://www.statniprijimacky.cz/{matematika,cestina}/ctyrlete-obory/testy-<ROK>
  https://www.statnimaturita-matika.cz/didakticky-test/didakticky-test-<ROK>
  https://www.statnimaturita-cestina.cz/didakticky-test-<ROK>  (případně /didakticky-test/…)

Bez závislostí (jen standardní knihovna). Mezi požadavky čeká, aby weby
nepřetěžoval (při rychlém procházení vracejí HTTP 429).

Příklad:
  python tools/crawl_catalog.py --from 2017 --to 2026            # náhled
  python tools/crawl_catalog.py --from 2017 --to 2026 --write    # zapsat do katalogu
"""
from __future__ import annotations

import argparse
import json
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "assets" / "catalog.json"
UA = {"User-Agent": "Mozilla/5.0 (test-prep-catalog-crawler)"}

TERMS = [
    (r"1-radny|1\.?-?radn", "1. řádný termín", "1r"),
    (r"2-radny|2\.?-?radn", "2. řádný termín", "2r"),
    (r"1-nahradni", "1. náhradní termín", "1n"),
    (r"2-nahradni", "2. náhradní termín", "2n"),
    (r"jaro|jarni", "jarní termín", "jaro"),
    (r"podzim", "podzimní termín", "podzim"),
]


def get(url: str) -> str | None:
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
            return r.read().decode("utf-8", errors="ignore")
    except urllib.error.HTTPError as e:
        print(f"  {e.code} {url}")
        return None
    except Exception as e:  # noqa: BLE001
        print(f"  ! {url}: {e}")
        return None
    finally:
        time.sleep(2.5)


def classify(pdf: str) -> tuple[str, str] | None:
    name = pdf.lower().rsplit("/", 1)[-1]
    for rx, label, short in TERMS:
        if re.search(rx, name):
            return label, short
    return None


def kind_of(pdf: str) -> str | None:
    n = pdf.lower().rsplit("/", 1)[-1]
    if "arch" in n:
        return "pdfSheet"
    if "klic" in n or "reseni" in n:
        return "pdfKey"
    if "zadani" in n or "test" in n:
        return "pdfTest"
    return None


def crawl(exam: str, subject: str, year: int, urls: list[str]) -> list[dict]:
    html = None
    for u in urls:
        html = get(u)
        if html:
            break
    if not html:
        return []
    pdfs = sorted(set(re.findall(r'href="([^"]+\.pdf)"', html)))
    out: dict[str, dict] = {}
    for p in pdfs:
        n = p.lower()
        if exam == "prijimacky" and ("osmilete" in n or "sestilete" in n):
            continue
        if "rozsir" in n:
            continue  # rozšiřující testy přidávej ručně (jiná délka)
        term = classify(p)
        k = kind_of(p)
        if not term or not k:
            continue
        label, short = term
        sid = {"matematika": "m", "cestina": "c"}[subject]
        tid = f"{'prij' if exam == 'prijimacky' else 'mat'}-{sid}-{year}-{short}"
        e = out.setdefault(tid, {"id": tid, "exam": exam, "subject": subject, "year": year, "term": label})
        e.setdefault(k, p if p.startswith("http") else urllib.parse.urljoin(urls[0], p))
    return [e for e in out.values() if "pdfTest" in e]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--from", dest="y0", type=int, default=2017)
    ap.add_argument("--to", dest="y1", type=int, default=2026)
    ap.add_argument("--write", action="store_true")
    a = ap.parse_args()

    found: list[dict] = []
    for y in range(a.y1, a.y0 - 1, -1):
        for subj in ("matematika", "cestina"):
            print(f"Přijímačky {subj} {y}")
            found += crawl("prijimacky", subj, y, [f"https://www.statniprijimacky.cz/{subj}/ctyrlete-obory/testy-{y}"])
        print(f"Maturita matematika {y}")
        found += crawl("maturita", "matematika", y, [f"https://www.statnimaturita-matika.cz/didakticky-test/didakticky-test-{y}"])
        print(f"Maturita čeština {y}")
        found += crawl("maturita", "cestina", y, [
            f"https://www.statnimaturita-cestina.cz/didakticky-test-{y}",
            f"https://www.statnimaturita-cestina.cz/didakticky-test/didakticky-test-{y}",
        ])

    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    have = {t["id"] for t in cat["tests"]}
    new = [t for t in found if t["id"] not in have]
    for t in new:
        print(f"+ {t['id']}: {t['term']}  {'(+klíč)' if 'pdfKey' in t else ''}")
    print(f"Nalezeno {len(found)}, nových {len(new)}.")
    if a.write and new:
        cat["tests"].extend(new)
        CATALOG.write_text(json.dumps(cat, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"Zapsáno do {CATALOG}")


if __name__ == "__main__":
    main()
