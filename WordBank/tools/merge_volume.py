#!/usr/bin/env python3
"""Moves a word bank volume into the app (for a release).

- Appends the volume's words to MATOPE/Resources/Data/onomatopoeia.json
- Preserves the main lifetime entitlement and existing disabled products
- Moves artwork already stored in WordBank/artwork into the app, with any
  alternates (<id>_01b.webp …) shown at random instead of the main picture
- Moves each voice's audio from WordBank/audio/<voice>/ into
  MATOPE/Resources/Audio/<voice>/ (files are <id>_<voice>.m4a), and example
  sentences from WordBank/audio/examples/ (<id>_<NN>_<voice>.m4a)
- Marks the volume file as released
- Rebuilds the translated meanings (i18n.py build)

Usage: python3 WordBank/tools/merge_volume.py 3 [--apply]
Default is a read-only release check. Existing lifetime entitlements are preserved.
"""
import argparse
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


def artwork_names(word):
    return {name for name in [word.get("artwork"), *(word.get("artworks") or []),
                              *(m.get("artwork") for m in word.get("meanings") or [])] if name}


def present(path):
    return path.is_file() and path.stat().st_size > 0


def missing_assets(words):
    """Require all declared art and all offered recorded voices, including examples."""
    missing = []
    for w in words:
        names = artwork_names(w)
        if not names:
            missing.append(f"{w['id']}: no artwork declared")
        for name in sorted(names):
            if not any(present(root / f"{name}.{ext}")
                       for root in (APP_ART, BANK_ART) for ext in ("webp", "png", "jpg", "jpeg", "heic")):
                missing.append(f"{w['id']}: missing artwork {name}")
        for voice in ("trencherd", "barney", "carla"):
            files = [(voice, f"{w.get('audio') or w['id']}_{voice}.m4a")]
            if voice == "trencherd":
                files += [("examples", f"{w['id']}_{i:02d}_{voice}.m4a")
                          for i, m in enumerate(w.get("meanings") or [], 1) if m.get("exampleJapanese")]
            for folder, name in files:
                if not any(present(root / folder / name) for root in (APP_AUDIO, BANK_AUDIO)):
                    missing.append(f"{w['id']}: missing recording {name}")
    return missing


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("volume", type=int, choices=range(2, 26))
    parser.add_argument("--apply", action="store_true", help="Merge after all release checks pass (default: read-only check)")
    args = parser.parse_args()
    vol = args.volume
    path = ROOT / "WordBank" / f"vol{vol:03d}.json"
    bank = json.load(open(path, encoding="utf-8"))
    app = json.load(open(APP_WORDS, encoding="utf-8"))
    have = {w["id"] for w in app["items"]}
    added = [w for w in bank["items"] if w["id"] not in have]
    money = json.load(open(MONEY, encoding="utf-8"))
    pack = f"vol{vol}"
    first, last = (vol - 1) * 100 + 1, vol * 100
    expected = {f"{i:05d}" for i in range(first, last + 1)}
    if len(bank["items"]) != 100 or {w["id"] for w in bank["items"]} != expected:
        raise SystemExit("Invalid volume IDs; expected 100 unique consecutive words")
    if any(w.get("packId") != pack for w in bank["items"]):
        raise SystemExit("Invalid pack ID in volume")
    if not added:
        print(f"vol{vol:03d} already included; no changes")
        return
    if len(added) != 100:
        raise SystemExit("Partial volume already included; reconcile before merging")
    if not {f"{i:05d}" for i in range(1, first)} <= have:
        raise SystemExit("Release preceding volumes first")
    if len(have) != len(app["items"]):
        raise SystemExit("Duplicate IDs in current app data")
    lifetime = next((p for p in money["products"] if p["id"] == "com.benkeicreate.matope.lifetime"), None)
    if not lifetime or any(not p.startswith("vol") for p in lifetime["packIds"]):
        raise SystemExit("Invalid lifetime product; do not change specialty entitlements")
    missing = missing_assets(added)
    translations = subprocess.run([sys.executable, str(ROOT / "WordBank/tools/i18n.py"),
                                   "check", f"vol{vol:03d}"], check=False)
    for problem in missing:
        print(problem)
    if missing or translations.returncode:
        raise SystemExit(f"NOT READY: {len(missing)} missing asset(s); translation status {translations.returncode}. No changes made.")
    print(f"READY: {len(added)} words, all declared artwork, recordings and translations present.")
    if not args.apply:
        print("Read-only check. Run with --apply to stage this volume.")
        return

    # Preserve the existing lifetime product; never enable old per-volume products.
    if not any(p["id"] == pack for p in money["packs"]):
        money["packs"].append({"id": pack, "name": f"Words {first}–{last}"})
    if pack not in lifetime["packIds"]:
        lifetime["packIds"].append(pack)
    app["items"] += added
    json.dump(app, open(APP_WORDS, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    json.dump(money, open(MONEY, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

    # Move any artwork already made for these words into the app.
    names = set()
    for w in added:
        names.add(w.get("artwork"))
        names.update(w.get("artworks") or [])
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
    print(f"merged {len(added)} words from vol{vol:03d}; lifetime preserved")

    # Spanish / Portuguese meanings for the new words (WordBank/i18n -> meanings.<lang>.json).
    subprocess.run([sys.executable, str(ROOT / "WordBank/tools/i18n.py"), "build"], check=True)


if __name__ == "__main__":
    main()
