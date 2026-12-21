#!/usr/bin/env python3
"""Moves a word bank volume into the app (for a release).

- Appends the volume's words to MATOPE/Resources/Data/onomatopoeia.json
- Adds the pack and a placeholder 100-word pack product
  (com.benkeicreate.matope.volN, $0.99 planned) to monetization.json
- Moves artwork already stored in WordBank/artwork into the app
- Marks the volume file as released

Usage: python3 WordBank/tools/merge_volume.py 2
Then create the product in App Store Connect (and MATOPE.storekit for local tests).
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP_WORDS = ROOT / "MATOPE/Resources/Data/onomatopoeia.json"
MONEY = ROOT / "MATOPE/Resources/Data/monetization.json"
BANK_ART = ROOT / "WordBank/artwork"
APP_ART = ROOT / "MATOPE/Resources/Artwork"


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
            "detail": f"Words {first} to {last}, each with its own artwork."})
    json.dump(money, open(MONEY, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    if in_bundle:
        print(f"note: {pack} is also part of a bundle product (e.g. the 500-word pack)")

    # Move any artwork already made for these words into the app.
    names = set()
    for w in added:
        names.add(w.get("artwork"))
        names.update(m.get("artwork") for m in w.get("meanings") or [])
    moved = 0
    for f in BANK_ART.glob("*.*"):
        if f.stem in names and not any(APP_ART.glob(f.stem + ".*")):
            shutil.move(str(f), APP_ART / f.name)
            moved += 1
    print(f"moved {moved} artwork files from WordBank/artwork")

    bank["status"] = "released"
    json.dump(bank, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"merged {len(added)} words from vol{vol:03d}; product {pid} added (placeholder)")


if __name__ == "__main__":
    main()
