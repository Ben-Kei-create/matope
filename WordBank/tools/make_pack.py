#!/usr/bin/env python3
"""Builds a specialist pack (dialect / kango / classical) from its source file.

Packs are separate from the numbered volumes: they have their own folder,
their own ID range and extra fields (region, sources, needsCheck).

Source: WordBank/packs/<pack>/source/<pack>.txt, one word per line:
  日本語 | ROMAJI | categories | 地域 ~ Region | source keys | meaning | [meaning ...] | art subject | mood | 絵の要約 | [要確認: メモ]
  kango: the 4th field is よく使う形 ~ Common phrase (or "-"), and 日本語 is written 漢字（よみ）, e.g. 悠々（ゆうゆう）.
  The reading is kept in "reading" and is what duplicate checks compare.
  A leading "=" on 日本語 (e.g. =グラグラ) marks a word whose form is already in the main
  vocabulary but whose regional meaning differs; it is kept and linked with "sameFormAs".
  meaning = translation ~ description ~ 日本語の例文 ~ example romaji ~ English example
Source keys refer to WordBank/packs/<pack>/sources.json.

Usage:  python3 WordBank/tools/make_pack.py dialect
Writes: WordBank/packs/<pack>/<pack>.json and ArtworkPrompts/packs/<pack>/briefs.json
Then:   python3 ArtworkPrompts/build_prompts.py   (writes ArtworkPrompts/packs/<pack>/prompts.md/.json)

ID ranges (never collide with 00001-02500 or each other):
  dialect 10001-19999, kango 20001-29999, classical 30001-39999
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BANK = HERE.parent
ROOT = BANK.parent
sys.path.insert(0, str(HERE))
from make_volume import COMPOSITIONS, CATEGORIES, fnv, load_all_words, palette, typeface  # noqa: E402
from styles import STYLES  # noqa: E402

PACKS = {
    "dialect": {"first_id": 10001, "title": "Dialects", "titleJa": "方言"},
    "kango": {"first_id": 20001, "title": "Kango", "titleJa": "漢語"},
    "classical": {"first_id": 30001, "title": "Classical", "titleJa": "古語"},
}


def hira(s):
    return "".join(chr(ord(c) - 0x60) if "ァ" <= c <= "ヶ" else c for c in s)


def key(w):
    """What two words are compared by: the kana reading if there is one, else the word itself."""
    return hira(w.get("reading") or w["japanese"])


def split_reading(jp):
    """悠々（ゆうゆう） -> ("悠々", "ゆうゆう"); キトキト -> ("キトキト", None)."""
    if jp.endswith("）") and "（" in jp:
        word, reading = jp[:-1].split("（", 1)
        return word.strip(), reading.strip()
    return jp, None


def parse(line, source_keys):
    parts = [p.strip() for p in line.split(" | ")]
    note = None
    if parts[-1].startswith("要確認"):
        note = parts.pop().split(":", 1)[-1].strip()
    if len(parts) < 9:
        raise SystemExit(f"bad line ({len(parts)} fields): {line}")
    jp, romaji = parts[0], parts[1]
    cats = [c.strip() for c in parts[2].split(",")]
    region = None if parts[3] == "-" else [x.strip() for x in parts[3].split(" ~ ")]
    if region is not None and len(region) != 2:
        raise SystemExit(f"bad region/phrase in {jp}: {parts[3]}")
    keys = [k.strip() for k in parts[4].split(",")]
    for k in keys:
        if k not in source_keys:
            raise SystemExit(f"unknown source key {k} in {jp}")
    subject, mood, summary = parts[-3], parts[-2], parts[-1]
    meanings = []
    for m in parts[5:-3]:
        f = [x.strip() for x in m.split(" ~ ")]
        if len(f) != 5:
            raise SystemExit(f"bad meaning in {jp}: {m}")
        meanings.append({"translation": f[0], "description": f[1], "exampleJapanese": f[2],
                         "exampleRomaji": f[3], "exampleEnglish": f[4]})
    return jp, romaji, cats, region, keys, meanings, subject, mood, summary, note


def main():
    pack = sys.argv[1]
    if pack not in PACKS:
        raise SystemExit(f"unknown pack {pack}; known: {', '.join(PACKS)}")
    cfg = PACKS[pack]
    folder = BANK / "packs" / pack
    src = folder / "source" / f"{pack}.txt"
    out_words = folder / f"{pack}.json"
    out_briefs = ROOT / "ArtworkPrompts" / "packs" / pack / "briefs.json"
    sources = json.load(open(folder / "sources.json", encoding="utf-8"))["sources"]

    valid_cats = {c["id"] for c in json.load(open(CATEGORIES, encoding="utf-8"))["categories"]}
    existing = load_all_words(exclude=out_words)
    # words a "=" line may point at: main vocabulary first, then other packs
    form_ids = {}
    for w in sorted(existing, key=lambda w: w.get("packId") in PACKS):
        form_ids.setdefault(key(w), w["id"])
    seen = {key(w) for w in existing}
    seen_written = {w["japanese"] for w in existing}
    used_bg = {w["backgroundColor"].upper() for w in existing}

    lines = [l for l in open(src, encoding="utf-8").read().splitlines() if l.strip() and not l.startswith("#")]
    pack_written, pack_kana = set(), set()
    items, briefs = [], []
    recent_styles, last_layout = [], None
    for n, line in enumerate(lines):
        jp, romaji, cats, region, keys, meanings, subject, mood, summary, note = parse(line, sources)
        marked = jp.startswith("=")
        jp, reading = split_reading(jp[1:] if marked else jp)
        k = hira(reading or jp)
        same_as = None
        if jp in pack_written or (jp in seen_written and not marked):
            raise SystemExit(f"duplicate word: {jp}")
        if marked:
            same_as = form_ids.get(k)
            if not same_as:
                raise SystemExit(f"{jp} is marked = but no word in the app, the bank or a pack has that form")
        elif k in seen or (reading is None and k in pack_kana):
            raise SystemExit(f"duplicate form (already in the app, the bank or a pack; mark with = if the meaning differs): {jp}")
        pack_written.add(jp)
        if reading is None:
            pack_kana.add(k)
        for c in cats:
            if c not in valid_cats:
                raise SystemExit(f"unknown category {c} in {jp}")
        if reading is None:
            seen.add(k)  # kana words: another kana spelling of the same sound is a duplicate
        wid = f"{cfg['first_id'] + n:05d}"
        bg, pr, se, ac = palette(jp, cats, used_bg)
        h = fnv(jp + "layout")
        layouts = ["center", "left", "overlap", "low"]
        layout = layouts[h % 4]
        if layout == last_layout:
            layout = layouts[(h + 1) % 4]
        last_layout = layout
        candidates = [k2 for k2, v in STYLES.items() if set(v[2]) & set(cats) and k2 not in recent_styles]
        if not candidates:
            candidates = [k2 for k2 in STYLES if k2 not in recent_styles]
        style = candidates[fnv(jp + "style") % len(candidates)]
        recent_styles = (recent_styles + [style])[-4:]
        sja, medium, _ = STYLES[style]
        item = {
            "id": wid, "japanese": jp, "romaji": romaji, "categoryIds": cats, "meanings": meanings,
            "artwork": f"{wid}_01", "audio": wid,
            "backgroundColor": bg, "primaryTextColor": pr, "secondaryTextColor": se,
            "relatedIds": [], "packId": pack,
            "style": {"typeface": typeface(jp, cats), "layout": layout, "accentColor": ac},
        }
        if reading:
            item["reading"] = reading
        if region:
            if pack == "dialect":
                item["region"] = {"ja": region[0], "en": region[1]}
            else:
                item["phrase"] = {"ja": region[0], "en": region[1]}
        item["sources"] = keys
        if same_as:
            item["sameFormAs"] = same_as
        if note:
            item["needsCheck"] = note
        items.append(item)
        briefs.append({
            "artwork": f"{wid}_01", "wordId": wid, "style": style, "styleJa": sja, "medium": medium,
            "subject": subject, "composition": COMPOSITIONS[fnv(jp + "c") % len(COMPOSITIONS)],
            "mood": mood, "summaryJa": summary,
        })
    for it in items:
        rel = [o["id"] for o in items if o is not it and o["categoryIds"][0] == it["categoryIds"][0]]
        rel.sort(key=lambda x: abs(int(x) - int(it["id"])))
        it["relatedIds"] = rel[:2]

    out_briefs.parent.mkdir(parents=True, exist_ok=True)
    json.dump({"pack": pack, "packId": pack, "title": cfg["title"], "titleJa": cfg["titleJa"], "status": "bank",
               "note": "Specialist pack. Not in the app yet. Sources are in sources.json; needsCheck marks words the owner should confirm.",
               "items": items}, open(out_words, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    json.dump({"pack": pack, "briefs": briefs}, open(out_briefs, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    flagged = sum(1 for i in items if "needsCheck" in i)
    print(f"{pack}: {len(items)} words, ids {items[0]['id']}-{items[-1]['id']}, needsCheck {flagged}")


if __name__ == "__main__":
    main()
