#!/usr/bin/env python3
"""Builds ready-to-paste image prompts for MATOPE artwork.

Constants : ArtworkPrompts/base.json            (rules every artwork follows)
Variables : ArtworkPrompts/briefs.json           (briefs for the first release)
            ArtworkPrompts/briefs/volNNN.json     (briefs for word bank volumes)
Colours   : MATOPE/Resources/Data/onomatopoeia.json (words in the app)
            WordBank/volNNN.json                  (words not in the app yet)

Output    : ArtworkPrompts/prompts.md / prompts.json         (words in the app)
            ArtworkPrompts/volumes/volNNN.md / volNNN.json   (each bank volume)

Usage:  python3 ArtworkPrompts/build_prompts.py
No third-party packages needed.
"""
import glob
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
APP_WORDS = ROOT / "MATOPE" / "Resources" / "Data" / "onomatopoeia.json"


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def make_entry(base, brief, word):
    colors = {
        "background": word.get("backgroundColor", "#1A1A1A"),
        "primary": word.get("primaryTextColor", "#FFFFFF"),
        "secondary": word.get("secondaryTextColor", "#BBBBBB"),
        "accent": (word.get("style") or {}).get("accentColor") or word.get("primaryTextColor", "#FFFFFF"),
    }
    meaning = ""
    for m in word.get("meanings", []):
        if m.get("artwork") == brief["artwork"]:
            meaning = m.get("translation", "")
    if not meaning and word.get("meanings"):
        meaning = word["meanings"][0].get("translation", "")
    rules = " ".join(r.format(**colors) for r in base["rules"])
    prompt = (
        f"{brief['medium']}. "
        f"Subject: {brief['subject']}. "
        f"Composition: {brief['composition']}. "
        f"Mood: {brief['mood']}. "
        f"It expresses the Japanese onomatopoeia \"{word['romaji'].lower()}\" ({meaning}). "
        f"{rules}"
    )
    return {
        "artwork": brief["artwork"],
        "file": f"MATOPE/Resources/Artwork/{brief['artwork']}.webp",
        "wordId": word["id"], "japanese": word["japanese"], "romaji": word["romaji"], "meaning": meaning,
        "style": brief["style"], "styleJa": brief["styleJa"], "summaryJa": brief["summaryJa"],
        "colors": colors, "prompt": prompt,
        "negativePrompt": base["negative"],
        "fallback": base.get("fallback", "").format(**colors),
    }


def write(entries, md_path, json_path, title, base):
    with open(json_path, "w", encoding="utf-8") as f:
        json.dump({"generatedFrom": ["base.json", "briefs"], "baseVersion": base.get("version"), "prompts": entries},
                  f, ensure_ascii=False, indent=2)
        f.write("\n")
    lines = [
        f"# {title}", "",
        "> このファイルは `build_prompts.py` が生成します。直接編集せず、briefs（語ごとの画風）か `base.json`（共通ルール）を直して再生成してください。",
        "", f"{len(entries)} prompts. Paste **Prompt** into the image generator; use **Negative** where the tool supports it.", "",
    ]
    for e in entries:
        lines += [
            f"## {e['artwork']} — {e['japanese']} {e['romaji']} ({e['meaning']})", "",
            f"- 画風：{e['styleJa']}（`{e['style']}`）",
            f"- 内容：{e['summaryJa']}",
            f"- 色：背景 {e['colors']['background']} / 主 {e['colors']['primary']} / アクセント {e['colors']['accent']} / 補助 {e['colors']['secondary']}",
            f"- 保存先：`{e['file']}`（背景透過のPNGをwebpに変換）", "",
            "**Prompt**", "", "```", e["prompt"], "```", "",
            "**Negative**", "", "```", e["negativePrompt"], "```", "",
        ]
        if e.get("fallback"):
            lines += [f"透過できないツールの場合：{e['fallback']}", ""]
    with open(md_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def check(entries, order, label, warnings):
    style_of = {}
    for e in entries:
        style_of.setdefault(e["wordId"], e["style"])
    for a, b in zip(order, order[1:]):
        if a in style_of and style_of.get(a) == style_of.get(b):
            warnings.append(f"{label}: words {a} and {b} sit next to each other and share style '{style_of[a]}'")
    covered = set(style_of)
    for wid in order:
        if wid not in covered:
            warnings.append(f"{label}: word {wid} has no brief yet")


def main():
    base = load(HERE / "base.json")
    briefs = load(HERE / "briefs.json")["briefs"]
    for f in sorted(glob.glob(str(HERE / "briefs" / "vol*.json"))):
        briefs += load(f)["briefs"]
    for f in sorted(glob.glob(str(HERE / "packs" / "*" / "briefs.json"))):
        briefs += load(f)["briefs"]
    by_artwork_word = {}
    for b in briefs:
        by_artwork_word.setdefault(b["wordId"], []).append(b)

    warnings = []
    app = load(APP_WORDS)
    app_words = app["items"] if isinstance(app, dict) else app
    app_ids = {w["id"] for w in app_words}

    def entries_for(words):
        out = []
        for w in words:
            for b in sorted(by_artwork_word.get(w["id"], []), key=lambda b: b["artwork"]):
                out.append(make_entry(base, b, w))
        return out

    app_entries = entries_for(app_words)
    check(app_entries, [w["id"] for w in app_words], "app", warnings)
    write(app_entries, HERE / "prompts.md", HERE / "prompts.json", "MATOPE artwork prompts (words in the app)", base)
    total = len(app_entries)

    (HERE / "volumes").mkdir(exist_ok=True)
    for f in sorted(glob.glob(str(ROOT / "WordBank" / "vol*.json"))):
        vol = load(f)
        words = [w for w in vol["items"] if w["id"] not in app_ids]
        if not words:
            continue
        tag = Path(f).stem
        entries = entries_for(words)
        check(entries, [w["id"] for w in words], tag, warnings)
        write(entries, HERE / "volumes" / f"{tag}.md", HERE / "volumes" / f"{tag}.json",
              f"MATOPE artwork prompts — word bank {tag}", base)
        total += len(entries)

    # specialist packs: WordBank/packs/<pack>/<pack>.json -> ArtworkPrompts/packs/<pack>/prompts.md/.json
    for f in sorted(glob.glob(str(ROOT / "WordBank" / "packs" / "*" / "*.json"))):
        data = load(f)
        if not (isinstance(data, dict) and "items" in data):
            continue
        pack = Path(f).parent.name
        entries = entries_for(data["items"])
        check(entries, [w["id"] for w in data["items"]], pack, warnings)
        out = HERE / "packs" / pack
        out.mkdir(parents=True, exist_ok=True)
        write(entries, out / "prompts.md", out / "prompts.json",
              f"MATOPE artwork prompts — {data.get('titleJa', pack)} pack", base)
        total += len(entries)

    for w in warnings:
        print("WARNING:", w, file=sys.stderr)
    print(f"Wrote {total} prompts ({len(app_entries)} for words in the app)")


if __name__ == "__main__":
    main()
