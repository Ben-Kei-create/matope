#!/usr/bin/env python3
"""Translations of meanings and example sentences (Spanish, Portuguese, ...).

The Japanese word and the Japanese example never change. What is translated,
per meaning, is the short gloss (`translation`), the explanation
(`description`) and the translation of the example sentence (`example`).
English stays the source: `source` in each entry is the English gloss the
translation was made from, so `check` can tell when the English has changed.

Files
- WordBank/i18n/<lang>/vol001.json ... vol025.json   main collection (vol001 = words 1-100)
- WordBank/packs/<pack>/i18n/<lang>.json              specialist packs (also `region` / `phrase`)
- MATOPE/Resources/Data/meanings.<lang>.json          built for the app: every word in
                                                      onomatopoeia.json and the bundled
                                                      dialect/kango packs that has a translation

Usage
  python3 WordBank/tools/i18n.py export DIR          write the English sources translators work from
  python3 WordBank/tools/i18n.py check [LANG ...] [UNIT ...]   every word and meaning present, nothing empty, nothing stale
  python3 WordBank/tools/i18n.py build               rebuild MATOPE/Resources/Data/meanings.<lang>.json

merge_volume.py runs `build` after moving a volume into the app.
To add a language: add its code to LANGUAGES, translate the files, run build,
and add it to MeaningLanguage in MATOPE/Models/MeaningLanguage.swift.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP_WORDS = ROOT / "MATOPE/Resources/Data/onomatopoeia.json"
APP_DATA = ROOT / "MATOPE/Resources/Data"
I18N = ROOT / "WordBank/i18n"
PACKS = ROOT / "WordBank/packs"
LANGUAGES = ["es", "pt-BR", "zh-Hant", "fr"]
PACK_NAMES = ["dialect", "kango"]


def load(path):
    return json.load(open(path, encoding="utf-8"))


def dump(obj, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)
        f.write("\n")


def volumes():
    """(name, items) for every unit that gets its own translation file."""
    app = load(APP_WORDS)["items"]
    units = [("vol001", [w for w in app if int(w["id"]) <= 100])]
    for vol in range(2, 26):
        path = ROOT / "WordBank" / f"vol{vol:03d}.json"
        if path.exists():
            units.append((f"vol{vol:03d}", load(path)["items"]))
    for pack in PACK_NAMES:
        path = PACKS / pack / f"{pack}.json"
        if path.exists():
            units.append((pack, load(path)["items"]))
    return units


def translation_path(unit, lang):
    if unit in PACK_NAMES:
        return PACKS / unit / "i18n" / f"{lang}.json"
    return I18N / lang / f"{unit}.json"


def source_item(w):
    item = {"id": w["id"], "japanese": w["japanese"], "meanings": [
        {"translation": m.get("translation", ""), "description": m.get("description", ""),
         "exampleJapanese": m.get("exampleJapanese", ""), "exampleEnglish": m.get("exampleEnglish", "")}
        for m in w.get("meanings") or []]}
    if isinstance(w.get("region"), dict) and w["region"].get("en"):
        item["region"] = w["region"]["en"]
    if isinstance(w.get("phrase"), dict) and w["phrase"].get("en"):
        item["phrase"] = w["phrase"]["en"]
    return item


def export(directory):
    out = Path(directory)
    for unit, items in volumes():
        dump({"unit": unit, "items": [source_item(w) for w in items]}, out / f"{unit}.json")
    print(f"wrote {len(volumes())} source files to {out}")


def check(langs, only=None):
    problems = 0
    for lang in langs:
        done = 0
        for unit, items in volumes():
            if only and unit not in only:
                continue
            path = translation_path(unit, lang)
            if not path.exists():
                print(f"{lang} {unit}: missing file")
                problems += 1
                continue
            data = load(path)
            got = {e["id"]: e for e in data.get("items", [])}
            for w in items:
                e = got.get(w["id"])
                if e is None:
                    print(f"{lang} {unit} {w['id']} {w['japanese']}: missing")
                    problems += 1
                    continue
                src = source_item(w)
                if len(e.get("meanings", [])) != len(src["meanings"]):
                    print(f"{lang} {unit} {w['id']}: {len(e.get('meanings', []))} meanings, English has {len(src['meanings'])}")
                    problems += 1
                    continue
                for i, (m, s) in enumerate(zip(e["meanings"], src["meanings"])):
                    for key in ("translation", "description", "example"):
                        if s["exampleJapanese"] == "" and key == "example":
                            continue
                        if not str(m.get(key, "")).strip():
                            print(f"{lang} {unit} {w['id']} meaning {i + 1}: empty {key}")
                            problems += 1
                    if m.get("source") != s["translation"]:
                        print(f"{lang} {unit} {w['id']} meaning {i + 1}: English changed "
                              f"({m.get('source')!r} -> {s['translation']!r}), check the translation")
                        problems += 1
                for key in ("region", "phrase"):
                    if key in src and not str(e.get(key, "")).strip():
                        print(f"{lang} {unit} {w['id']}: empty {key}")
                        problems += 1
                done += 1
            extra = set(got) - {w["id"] for w in items}
            if extra:
                print(f"{lang} {unit}: ids not in the English data: {sorted(extra)[:5]}")
                problems += 1
        print(f"{lang}: {done} words checked")
    print("ok" if problems == 0 else f"{problems} problem(s)")
    return problems


def app_word_ids():
    """IDs currently bundled in the app: the main collection plus specialty packs."""
    ids = {w["id"] for w in load(APP_WORDS)["items"]}
    for pack in PACK_NAMES:
        path = APP_DATA / f"{pack}.json"
        if path.exists():
            ids.update(w["id"] for w in load(path)["items"])
    return ids


def build():
    app_ids = app_word_ids()
    for lang in LANGUAGES:
        table = {}
        for unit, _ in volumes():
            path = translation_path(unit, lang)
            if not path.exists():
                continue
            for e in load(path).get("items", []):
                if e["id"] not in app_ids or e["id"] in table:
                    continue
                entry = {"meanings": [{"translation": m.get("translation", ""),
                                       "description": m.get("description", ""),
                                       "example": m.get("example", ""),
                                       "source": m.get("source", "")}
                                      for m in e.get("meanings", [])]}
                for key in ("region", "phrase"):
                    if e.get(key):
                        entry[key] = e[key]
                table[e["id"]] = entry
        out = APP_DATA / f"meanings.{lang}.json"
        with open(out, "w", encoding="utf-8") as f:
            json.dump({"language": lang, "items": dict(sorted(table.items()))}, f,
                      ensure_ascii=False, separators=(",", ":"))
            f.write("\n")
        print(f"{out.relative_to(ROOT)}: {len(table)} of {len(app_ids)} app words")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    cmd = sys.argv[1]
    if cmd == "export":
        export(sys.argv[2])
    elif cmd == "check":
        args = sys.argv[2:]
        langs = [a for a in args if a in LANGUAGES] or LANGUAGES
        only = [a for a in args if a not in LANGUAGES] or None
        sys.exit(1 if check(langs, only) else 0)
    elif cmd == "build":
        build()
    else:
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main()
