#!/usr/bin/env python3
"""Moves a word bank volume into the app (for a release).

- Appends the volume's words to MATOPE/Resources/Data/onomatopoeia.json
- Adds the pack and a placeholder 100-word pack product
  (com.benkeicreate.matope.volN, $0.99 planned) to monetization.json
- Moves artwork already stored in WordBank/artwork into the app, with any
  alternates (<id>_01b.webp …) shown at random instead of the main picture
- Moves each voice's audio from WordBank/audio/<voice>/ into
  MATOPE/Resources/Audio/<voice>/ (files are <id>_<voice>.m4a), and example
  sentences from WordBank/audio/examples/ (<id>_<NN>_<voice>.m4a)
- Marks the volume file as released
- Rebuilds the translated meanings (i18n.py build)

Usage: python3 WordBank/tools/merge_volume.py 2
Then create the product in App Store Connect (and MATOPE.storekit for local tests).
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP_WORDS = ROOT / "MATOPE/Resources/Data/onomatopoeia.json"
MONEY = ROOT / "MATOPE/Resources/Data/monetization.json"
BANK_ART = ROOT / "WordBank/artwork"
APP_ART = ROOT / "MATOPE/Resources/Artwork"
BANK_AUDIO = ROOT / "WordBank/audio"
APP_AUDIO = ROOT / "MATOPE/Resources/Audio"


def main():
    vol = int(sys.argv[1])
    path = ROOT / "WordBank" / f"vol{vol:03d}.json"
    bank = json.load(open(path, encoding="utf-8"))
    app = json.load(open(APP_WORDS, encoding="utf-8"))
    have = {w["id"] for w in app["items"]}
    added = [w for w in bank["items"] if w["id"] not in have]
    app["items"] += added
    json.dump(app, open(APP_WORDS, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

    money = json.load(open(MONEY, encoding="utf-8"))
    pack = f"vol{vol}"
    first, last = (vol - 1) * 100 + 1, vol * 100
    if not any(p["id"] == pack for p in money["packs"]):
        money["packs"].append({"id": pack, "name": f"Words {first}–{last}"})
    # Every volume can be bought as a 100-word pack. Bundles (several packs,
    # "*") and subscriptions stay after the single packs.
    pid = f"com.benkeicreate.matope.vol{vol}"
    in_bundle = any(pack in p["packIds"] for p in money["products"] if len(p["packIds"]) > 1)
    if not any(p["id"] == pid for p in money["products"]):
        at = next((i for i, p in enumerate(money["products"])
                   if len(p["packIds"]) > 1 or "*" in p["packIds"] or p.get("kind") == "subscription"),
                  len(money["products"]))
        money["products"].insert(at, {
            "id": pid, "kind": "oneTime", "packIds": [pack], "headline": "100 More Words",
            "detail": f"Words {first} to {last}, each with its own artwork.",
            "localized": {
                "es": {"headline": "100 palabras más",
                       "detail": f"Las palabras {first} a {last}, cada una con su propia ilustración."},
                "pt-BR": {"headline": "Mais 100 palavras",
                          "detail": f"As palavras {first} a {last}, cada uma com sua própria ilustração."},
                "zh-Hant": {"headline": "再加 100 個詞",
                            "detail": f"第 {first} 到 {last} 個詞，各有專屬插畫。"},
                "fr": {"headline": "100 mots de plus",
                       "detail": f"Les mots {first} à {last}, chacun avec sa propre illustration."}}})
    json.dump(money, open(MONEY, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    if in_bundle:
        print(f"note: {pack} is also part of a bundle product (e.g. the 500-word pack)")

    # Move any artwork already made for these words into the app.
    names = set()
    for w in added:
        names.add(w.get("artwork"))
        names.update(m.get("artwork") for m in w.get("meanings") or [])
    # Alternates of the same picture (<name>b, <name>c, <name>d) go too: the app
    # shows one of them at random each launch (ArtworkVariants.swift).
    names |= {n + s for n in names if n for s in "bcd"}
    moved = 0
    for f in BANK_ART.glob("*.*"):
        if f.stem in names and not any(APP_ART.glob(f.stem + ".*")):
            shutil.move(str(f), APP_ART / f.name)
            moved += 1
    print(f"moved {moved} artwork files from WordBank/artwork")

    # Move each voice's recordings for these words (WordBank/audio/<voice>/<id>_<voice>.m4a)
    # and their example sentences (WordBank/audio/examples/<id>_<NN>_<voice>.m4a).
    ids = {w["id"] for w in added} | {w["audio"] for w in added if w.get("audio")}
    moved = 0
    for voice_dir in sorted(d for d in BANK_AUDIO.glob("*") if d.is_dir()):
        target = APP_AUDIO / voice_dir.name
        for f in voice_dir.glob("*.*"):
            if f.stem.split("_", 1)[0] in ids and not (target / f.name).exists():
                target.mkdir(parents=True, exist_ok=True)
                shutil.move(str(f), target / f.name)
                moved += 1
    print(f"moved {moved} audio files from WordBank/audio")

    bank["status"] = "released"
    json.dump(bank, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"merged {len(added)} words from vol{vol:03d}; product {pid} added (placeholder)")

    # Spanish / Portuguese meanings for the new words (WordBank/i18n -> meanings.<lang>.json).
    subprocess.run([sys.executable, str(ROOT / "WordBank/tools/i18n.py"), "build"], check=False)


if __name__ == "__main__":
    main()
