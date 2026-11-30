#!/usr/bin/env python3
"""
video_timestamps.py – najde ve videorozboru testu časy, kde začíná řešení
jednotlivých úloh, a zapíše je do assets/tests/<id>.json (pole videoT).

Postup (od nejlevnějšího po nejchytřejší):
  1. Kapitoly videa (YouTube chapters) – „Úloha 5“, „5.“, „Ú5“ …
  2. Titulky (české automatické/ruční) – hledání frází „úloha číslo 5“, „pátá úloha“…
  3. AI (Claude) – přepis s časy + seznam úloh → JSON s časy. Řeší i případy,
     kdy autor úlohu nevysloví číslem („teď ta s trojúhelníkem…“).

Vyžaduje:  pip install yt-dlp anthropic
           API klíč v ANTHROPIC_API_KEY (nebo přihlášení `ant auth login`)

Příklady:
  python tools/video_timestamps.py --test prij-m-2024-1r --video https://www.youtube.com/watch?v=XXXX
  python tools/video_timestamps.py --test prij-m-2024-1r --search "@marekvalasek7251 přijímačky 2024 matematika 1. řádný"
  python tools/video_timestamps.py --test prij-m-2024-1r --video URL --no-ai     # jen kapitoly/titulky
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTS = ROOT / "assets" / "tests"

ORDINALS = {
    1: "první", 2: "druh", 3: "třetí", 4: "čtvrt", 5: "pát", 6: "šest", 7: "sedm", 8: "osm",
    9: "devát", 10: "desát", 11: "jedenáct", 12: "dvanáct", 13: "třináct", 14: "čtrnáct",
    15: "patnáct", 16: "šestnáct", 17: "sedmnáct", 18: "osmnáct", 19: "devatenáct", 20: "dvacát",
}


def ytdlp():
    try:
        import yt_dlp  # type: ignore
    except ImportError:
        sys.exit("Chybí yt-dlp: pip install yt-dlp")
    return yt_dlp


def fetch_video(url_or_search: str, is_search: bool) -> tuple[dict, list[tuple[float, str]]]:
    """Vrátí metadata videa a titulky jako [(sekunda, text)]."""
    yt_dlp = ytdlp()
    tmp = Path(tempfile.mkdtemp(prefix="vt_"))
    opts = {
        "skip_download": True,
        "writesubtitles": True,
        "writeautomaticsub": True,
        "subtitleslangs": ["cs", "cs-orig", "sk"],
        "subtitlesformat": "vtt",
        "outtmpl": str(tmp / "%(id)s.%(ext)s"),
        "quiet": True,
        "noplaylist": True,
    }
    target = f"ytsearch1:{url_or_search}" if is_search else url_or_search
    with yt_dlp.YoutubeDL(opts) as ydl:
        info = ydl.extract_info(target, download=True)
    if info and info.get("entries"):
        info = info["entries"][0]
    cues: list[tuple[float, str]] = []
    for vtt in sorted(tmp.glob("*.vtt")):
        cues = parse_vtt(vtt.read_text(encoding="utf-8", errors="ignore"))
        if cues:
            break
    return info, cues


def parse_vtt(text: str) -> list[tuple[float, str]]:
    cues, start, buf, last = [], None, [], ""
    for line in text.splitlines():
        m = re.match(r"(\d+):(\d+):(\d+)\.\d+\s+-->", line) or re.match(r"(\d+):(\d+)\.\d+\s+-->", line)
        if m:
            g = [int(x) for x in m.groups()]
            start = g[0] * 3600 + g[1] * 60 + g[2] if len(g) == 3 else g[0] * 60 + g[1]
            buf = []
        elif line.strip() == "" and start is not None:
            t = re.sub(r"<[^>]+>", "", " ".join(buf)).strip()
            if t and t != last:
                cues.append((float(start), t))
                last = t
            start = None
        elif start is not None:
            buf.append(line)
    return cues


def from_chapters(info: dict, ids: list[str]) -> dict[str, int]:
    out: dict[str, int] = {}
    for ch in info.get("chapters") or []:
        title = ch.get("title", "")
        m = re.search(r"(?:úloh[ay]?|ú\.?|uloha|task|č\.)?\s*(\d{1,2}(?:\.\d)?)", title, re.I)
        if m and m.group(1) in ids and m.group(1) not in out:
            out[m.group(1)] = int(ch["start_time"])
    return out


def from_subtitles(cues: list[tuple[float, str]], ids: list[str]) -> dict[str, int]:
    out: dict[str, int] = {}
    for tid in ids:
        if "." in tid:
            continue  # podúlohy dědí čas nadřazené úlohy
        n = int(tid)
        pats = [rf"úloh\w*\s+(?:číslo\s+)?{n}\b", rf"\b{n}\.\s*úloh", rf"\bčísl\w*\s+{n}\b"]
        if n in ORDINALS:
            pats.append(rf"\b{ORDINALS[n]}\w*\s+úloh")
        for sec, txt in cues:
            if any(re.search(p, txt, re.I) for p in pats):
                if sec >= max(out.values(), default=0):  # časy musí jít po sobě
                    out[tid] = int(sec)
                    break
    return out


def from_ai(info: dict, cues: list[tuple[float, str]], tasks: list[dict], known: dict[str, int]) -> dict[str, int]:
    """Claude dostane přepis s časy a popis úloh a vrátí časy začátků řešení."""
    import anthropic

    transcript = "\n".join(f"[{int(s)//60:02d}:{int(s)%60:02d}] {t}" for s, t in cues)
    task_list = "\n".join(
        f"- úloha {t['id']}: {t.get('text', '')[:140]} (správně: {t.get('answer', '')})" for t in tasks
    )
    chapters = "\n".join(f"- {int(c['start_time'])} s: {c.get('title', '')}" for c in info.get("chapters") or [])
    schema = {
        "type": "object",
        "properties": {
            "timestamps": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {
                        "task_id": {"type": "string"},
                        "seconds": {"type": "integer"},
                        "confidence": {"type": "string", "enum": ["high", "medium", "low"]},
                    },
                    "required": ["task_id", "seconds", "confidence"],
                    "additionalProperties": False,
                },
            }
        },
        "required": ["timestamps"],
        "additionalProperties": False,
    }
    prompt = (
        f"Video: {info.get('title')} ({info.get('duration')} s)\n\n"
        f"Kapitoly:\n{chapters or '(žádné)'}\n\n"
        f"Již nalezené časy (ověř, případně oprav): {json.dumps(known, ensure_ascii=False)}\n\n"
        f"Úlohy testu:\n{task_list}\n\n"
        f"Přepis titulků s časy [mm:ss]:\n{transcript}\n\n"
        "Najdi pro každou úlohu sekundu, kdy autor videa začíná její řešení (ne kdy ji jen zmíní "
        "v přehledu). Časy musí růst s pořadím úloh. Úlohy, které ve videu nejsou, vynech. "
        "Podúlohy (např. 5.1) vynech – použije se čas úlohy 5."
    )
    client = anthropic.Anthropic()
    with client.beta.messages.stream(
        model="claude-opus-5-5",
        max_tokens=16000,
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
        output_config={"effort": "high", "format": {"type": "json_schema", "schema": schema}},
        messages=[{"role": "user", "content": prompt}],
    ) as stream:
        msg = stream.get_final_message()
    if msg.stop_reason == "refusal":
        print("AI odmítla požadavek – používám jen kapitoly/titulky.", file=sys.stderr)
        return {}
    text = "".join(b.text for b in msg.content if b.type == "text")
    data = json.loads(text)
    return {x["task_id"]: int(x["seconds"]) for x in data["timestamps"] if x["confidence"] != "low"}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--test", required=True, help="id testu (název souboru v assets/tests bez .json)")
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--video", help="URL videa na YouTube")
    g.add_argument("--search", help="hledaný výraz na YouTube (vezme se první výsledek)")
    ap.add_argument("--channel", default=None, help="název kanálu pro zápis do dat")
    ap.add_argument("--no-ai", action="store_true", help="nepoužívat Claude, jen kapitoly a titulky")
    ap.add_argument("--dry-run", action="store_true", help="jen vypsat, nic nezapisovat")
    a = ap.parse_args()

    path = TESTS / f"{a.test}.json"
    if not path.exists():
        sys.exit(f"{path} neexistuje – nejdřív naimportuj klíč (tools/import_key.py).")
    data = json.loads(path.read_text(encoding="utf-8"))
    tasks = data["tasks"]
    ids = [t["id"] for t in tasks] + [i["id"] for t in tasks for i in t.get("items", [])]

    info, cues = fetch_video(a.search or a.video, is_search=bool(a.search))
    url = f"https://www.youtube.com/watch?v={info['id']}"
    print(f"Video: {info.get('title')}  ({url}), titulků: {len(cues)}, kapitol: {len(info.get('chapters') or [])}")

    found = from_chapters(info, ids)
    print(f"  kapitoly:  {len(found)} úloh")
    for k, v in from_subtitles(cues, ids).items():
        found.setdefault(k, v)
    print(f"  + titulky: {len(found)} úloh")
    if not a.no_ai and cues:
        ai = from_ai(info, cues, tasks, found)
        found.update(ai)
        print(f"  + AI:      {len(found)} úloh")

    for t in tasks:
        if t["id"] in found:
            t["videoT"] = found[t["id"]]
    data["video"] = {"url": url, "channel": a.channel or info.get("channel") or info.get("uploader")}

    for t in tasks:
        s = t.get("videoT")
        print(f"   úloha {t['id']:>5}: {'—' if s is None else f'{s//60:02d}:{s%60:02d}'}")
    if a.dry_run:
        return
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Zapsáno do {path}")


if __name__ == "__main__":
    main()
