#!/usr/bin/env python3
"""Builds ready-to-paste image prompts for MATOPE artwork.

Constants : ArtworkPrompts/base.json   (rules every artwork follows)
Variables : ArtworkPrompts/briefs.json (one art brief per artwork file)
Colours   : MATOPE/Resources/Data/onomatopoeia.json (each word's palette)

Output    : ArtworkPrompts/prompts.md   (for people: copy and paste)
            ArtworkPrompts/prompts.json (for batch pipelines)

Usage:  python3 ArtworkPrompts/build_prompts.py
No third-party packages needed.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
WORDS = ROOT / "MATOPE" / "Resources" / "Data" / "onomatopoeia.json"


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def main():
    base = load(HERE / "base.json")
    briefs = load(HERE / "briefs.json")["briefs"]
    words_file = load(WORDS)
    words = words_file["items"] if isinstance(words_file, dict) else words_file
    by_id = {w["id"]: w for w in words}
    order = [w["id"] for w in words]

    warnings = []
    entries = []
    for brief in briefs:
        word = by_id.get(brief["wordId"])
        if word is None:
            warnings.append(f"brief {brief['artwork']}: word {brief['wordId']} is not in onomatopoeia.json")
            continue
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
        entries.append({
            "artwork": brief["artwork"],
            "file": f"MATOPE/Resources/Artwork/{brief['artwork']}.webp",
            "wordId": word["id"],
            "japanese": word["japanese"],
            "romaji": word["romaji"],
            "meaning": meaning,
            "style": brief["style"],
            "styleJa": brief["styleJa"],
            "summaryJa": brief["summaryJa"],
            "colors": colors,
            "prompt": prompt,
            "negativePrompt": base["negative"],
            "fallback": base.get("fallback", "").format(**colors),
        })

    # Every word should have at least one brief.
    covered = {e["wordId"] for e in entries}
    for wid in order:
        if wid not in covered:
            warnings.append(f"word {wid} {by_id[wid]['japanese']} has no brief yet")

    # One word, one design: neighbours in viewing order should not share a style.
    style_of = {}
    for e in entries:
        style_of.setdefault(e["wordId"], e["style"])
    for a, b in zip(order, order[1:]):
        if a in style_of and style_of.get(a) == style_of.get(b):
            warnings.append(f"words {a} and {b} sit next to each other and share style '{style_of[a]}'")

    entries.sort(key=lambda e: (order.index(e["wordId"]) if e["wordId"] in order else 10**9, e["artwork"]))

    with open(HERE / "prompts.json", "w", encoding="utf-8") as f:
        json.dump({"generatedFrom": ["base.json", "briefs.json", "onomatopoeia.json"],
                   "baseVersion": base.get("version"), "prompts": entries},
                  f, ensure_ascii=False, indent=2)
        f.write("\n")

    lines = [
        "# MATOPE artwork prompts",
        "",
        "> このファイルは `build_prompts.py` が生成します。直接編集せず、`briefs.json`（語ごとの画風）か `base.json`（共通ルール）を直して再生成してください。",
        "",
        f"{len(entries)} prompts. Paste **Prompt** into the image generator; use **Negative** where the tool supports it.",
        "",
    ]
    for e in entries:
        lines += [
            f"## {e['artwork']} — {e['japanese']} {e['romaji']} ({e['meaning']})",
            "",
            f"- 画風：{e['styleJa']}（`{e['style']}`）",
            f"- 内容：{e['summaryJa']}",
            f"- 色：背景 {e['colors']['background']} / 主 {e['colors']['primary']} / アクセント {e['colors']['accent']} / 補助 {e['colors']['secondary']}",
            f"- 保存先：`{e['file']}`（背景透過のPNGをwebpに変換）",
            "",
            "**Prompt**",
            "",
            "```",
            e["prompt"],
            "```",
            "",
            "**Negative**",
            "",
            "```",
            e["negativePrompt"],
            "```",
            "",
        ]
        if e.get("fallback"):
            lines += [f"透過できないツールの場合：{e['fallback']}", ""]
    with open(HERE / "prompts.md", "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    for w in warnings:
        print("WARNING:", w, file=sys.stderr)
    print(f"Wrote {len(entries)} prompts to prompts.md and prompts.json")


if __name__ == "__main__":
    main()
