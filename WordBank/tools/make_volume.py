#!/usr/bin/env python3
"""Turns an authored source file (WordBank/source/volNNN.txt) into word data
and art briefs, with colours, typeface, layout and art style assigned by rule.

Source line format (one word per line, fields separated by " | "):
  日本語 | ROMAJI | category,category | meaning | [meaning ...] | art subject | mood | 絵の要約
where each meaning is:  translation ~ description ~ 日本語の例文 ~ English example

Usage: python3 WordBank/tools/make_volume.py 2
Writes: WordBank/vol002.json and ArtworkPrompts/briefs/vol002.json
"""
import colorsys
import glob
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BANK = HERE.parent
ROOT = BANK.parent
APP_WORDS = ROOT / "MATOPE/Resources/Data/onomatopoeia.json"
CATEGORIES = ROOT / "MATOPE/Resources/Data/categories.json"
sys.path.insert(0, str(HERE))
from styles import STYLES  # noqa: E402

HUE = {"light": 48, "emotions": 330, "texture": 28, "food": 18, "movement": 195,
       "nature": 135, "body": 8, "sounds": 265, "facial-expressions": 52, "daily-life": 210}
COMPOSITIONS = [
    "Subject centered with generous empty space all around",
    "Subject slightly low in the frame, open space above it",
    "Subject on a gentle diagonal from lower left to upper right",
    "Subject slightly above center, small details drifting outward",
    "Subject large and centered, nearly filling the safe area",
    "Subject slightly left of center, a few small elements trailing to the right",
]


def fnv(s):
    h = 0xcbf29ce484222325
    for b in s.encode():
        h ^= b
        h = (h * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF
    return h


def hexrgb(h, l, s):
    r, g, b = colorsys.hls_to_rgb((h % 360) / 360, l, s)
    return "#%02X%02X%02X" % (round(r * 255), round(g * 255), round(b * 255))


def lum(hx):
    hx = hx.lstrip("#")
    def f(c):
        c = int(c, 16) / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = f(hx[0:2]), f(hx[2:4]), f(hx[4:6])
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = sorted([lum(a), lum(b)], reverse=True)
    return (la + 0.05) / (lb + 0.05)


def palette(word, cats, used_bg):
    h0 = fnv(word)
    hue = HUE.get(cats[0], 200) + ((h0 >> 8) % 80) - 40
    dark = (h0 >> 3) & 1 == 1
    sat = 0.35 + ((h0 >> 16) % 30) / 100
    for attempt in range(40):
        hh = hue + attempt * 9
        if dark:
            bg = hexrgb(hh, 0.14 + ((h0 >> 24) % 10) / 100, sat)
            pr = hexrgb(hh, 0.93, 0.45)
            se = hexrgb(hh, 0.72, 0.25)
            ac = hexrgb(hh + 150, 0.64, 0.78)
        else:
            bg = hexrgb(hh, 0.84 + ((h0 >> 24) % 8) / 100, sat + 0.1)
            pr = hexrgb(hh, 0.14, 0.55)
            se = hexrgb(hh, 0.38, 0.3)
            ac = hexrgb(hh + 150, 0.5, 0.72)
        if bg in used_bg:
            continue
        if contrast(bg, pr) >= 7 and contrast(bg, se) >= 3:
            used_bg.add(bg)
            return bg, pr, se, ac
    raise SystemExit(f"could not find a palette for {word}")


def typeface(word, cats):
    h = fnv(word + "t")
    c = set(cats)
    if c & {"emotions", "nature"} and not c & {"sounds"}:
        options = ["mincho", "mincho", "rounded", "gothic"]
    elif c & {"texture", "food", "facial-expressions"}:
        options = ["rounded", "rounded", "gothic", "mincho"]
    else:
        options = ["gothic", "gothic", "rounded", "mincho"]
    return options[h % len(options)]


def load_all_words(exclude=None):
    """Every word in the app and in the bank, except the volume file being rebuilt."""
    words = []
    app = json.load(open(APP_WORDS, encoding="utf-8"))
    words += app["items"] if isinstance(app, dict) else app
    app_ids = {w["id"] for w in words}
    for f in sorted(glob.glob(str(BANK / "vol*.json"))):
        if exclude and Path(f) == exclude:
            continue
        words += [w for w in json.load(open(f, encoding="utf-8"))["items"] if w["id"] not in app_ids]
    # specialist packs (WordBank/packs/<pack>/<pack>.json), so no word lands in a volume and a pack twice
    for f in sorted(glob.glob(str(BANK / "packs" / "*" / "*.json"))):
        if exclude and Path(f) == exclude:
            continue
        data = json.load(open(f, encoding="utf-8"))
        if isinstance(data, dict) and "items" in data:
            words += data["items"]
    return words


def parse(line):
    parts = [p.strip() for p in line.split(" | ")]
    if len(parts) < 7:
        raise SystemExit(f"bad line ({len(parts)} fields): {line}")
    jp, romaji, cats = parts[0], parts[1], [c.strip() for c in parts[2].split(",")]
    subject, mood, summary = parts[-3], parts[-2], parts[-1]
    meanings = []
    for m in parts[3:-3]:
        f = [x.strip() for x in m.split(" ~ ")]
        # 英訳 ~ 説明 ~ 例文 ~ 例文の英訳, or with the example's romaji before the English (5 fields)
        if len(f) == 4:
            meanings.append({"translation": f[0], "description": f[1], "exampleJapanese": f[2], "exampleEnglish": f[3]})
        elif len(f) == 5:
            meanings.append({"translation": f[0], "description": f[1], "exampleJapanese": f[2],
                             "exampleRomaji": f[3], "exampleEnglish": f[4]})
        else:
            raise SystemExit(f"bad meaning in {jp}: {m}")
    return jp, romaji, cats, meanings, subject, mood, summary


def main():
    vol = int(sys.argv[1])
    tag = f"vol{vol:03d}"
    src = BANK / "source" / f"{tag}.txt"
    out_words = BANK / f"{tag}.json"
    out_briefs = ROOT / "ArtworkPrompts" / "briefs" / f"{tag}.json"

    valid_cats = {c["id"] for c in json.load(open(CATEGORIES, encoding="utf-8"))["categories"]}
    existing = load_all_words(exclude=out_words)
    seen_jp = {w["japanese"] for w in existing}
    used_bg = {w["backgroundColor"].upper() for w in existing}
    next_id = (vol - 1) * 100 + 1  # vol002 starts at 00101, so IDs never shift on rebuild

    # Keep the example romaji already in the volume file when the Japanese example is unchanged,
    # so rebuilding from source/*.txt doesn't drop it.
    old_romaji = {}
    if out_words.exists():
        for w in json.load(open(out_words, encoding="utf-8"))["items"]:
            for m in w["meanings"]:
                if m.get("exampleRomaji"):
                    old_romaji[(w["japanese"], m["exampleJapanese"])] = m["exampleRomaji"]

    lines = [l for l in open(src, encoding="utf-8").read().splitlines() if l.strip() and not l.startswith("#")]
    items, briefs = [], []
    recent_styles, last_layout = [], None
    for n, line in enumerate(lines):
        jp, romaji, cats, meanings, subject, mood, summary = parse(line)
        for i, m in enumerate(meanings):
            if "exampleRomaji" not in m and (jp, m["exampleJapanese"]) in old_romaji:
                meanings[i] = {"translation": m["translation"], "description": m["description"],
                               "exampleJapanese": m["exampleJapanese"],
                               "exampleRomaji": old_romaji[(jp, m["exampleJapanese"])],
                               "exampleEnglish": m["exampleEnglish"]}
        if jp in seen_jp:
            raise SystemExit(f"duplicate word: {jp}")
        for c in cats:
            if c not in valid_cats:
                raise SystemExit(f"unknown category {c} in {jp}")
        seen_jp.add(jp)
        wid = f"{next_id + n:05d}"
        bg, pr, se, ac = palette(jp, cats, used_bg)
        h = fnv(jp + "layout")
        layouts = ["center", "left", "overlap", "low"]
        layout = layouts[h % 4]
        if layout == last_layout:
            layout = layouts[(h + 1) % 4]
        last_layout = layout
        candidates = [k for k, v in STYLES.items() if set(v[2]) & set(cats) and k not in recent_styles]
        if not candidates:
            candidates = [k for k in STYLES if k not in recent_styles]
        style = candidates[fnv(jp + "style") % len(candidates)]
        recent_styles = (recent_styles + [style])[-4:]
        sja, medium, _ = STYLES[style]
        items.append({
            "id": wid, "japanese": jp, "romaji": romaji, "categoryIds": cats, "meanings": meanings,
            "artwork": f"{wid}_01", "audio": wid,
            "backgroundColor": bg, "primaryTextColor": pr, "secondaryTextColor": se,
            "relatedIds": [], "packId": f"vol{vol}",
            "style": {"typeface": typeface(jp, cats), "layout": layout, "accentColor": ac},
        })
        briefs.append({
            "artwork": f"{wid}_01", "wordId": wid, "style": style, "styleJa": sja, "medium": medium,
            "subject": subject, "composition": COMPOSITIONS[fnv(jp + "c") % len(COMPOSITIONS)],
            "mood": mood, "summaryJa": summary,
        })
    # related: words in this volume that share the first category, nearest neighbours
    for i, it in enumerate(items):
        rel = [o["id"] for o in items if o is not it and o["categoryIds"][0] == it["categoryIds"][0]]
        rel.sort(key=lambda x: abs(int(x) - int(it["id"])))
        it["relatedIds"] = rel[:2]

    out_briefs.parent.mkdir(parents=True, exist_ok=True)
    json.dump({"volume": vol, "packId": f"vol{vol}", "status": "bank",
               "note": "Word bank volume. Not in the app yet; merge with WordBank/tools/merge_volume.py when releasing.",
               "items": items}, open(out_words, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    json.dump({"volume": vol, "briefs": briefs}, open(out_briefs, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"{tag}: {len(items)} words, ids {items[0]['id']}-{items[-1]['id']}")


if __name__ == "__main__":
    main()
