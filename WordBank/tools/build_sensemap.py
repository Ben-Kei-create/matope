#!/usr/bin/env python3
"""Places every word (the app's words and all of WordBank) on the Sense Map.

Writes MATOPE/Resources/Data/sensemap.json:

    { "version": 1, "points": { "00001": [x, y, "f"], ... } }

  x  0 = soft (やわらか) … 1 = hard (かたい)
  y  0 = sound (音)      … 1 = manner (様子)        — inside the main field
  "f" = main field, "o" = the band below it: feelings & other (気持ち・その他)

The app only reads this file, so a word's place can be moved by hand here
(add it to OVERRIDES) without touching Swift. Words missing from the file
still appear: the app puts them in the band.

How a word is placed
- soft/hard: the sounds of the word (voiced ゛ = heavy and rough, k/t = hard and
  crisp, h/f/m/n/w/y = soft, ぷ/ぴ = light), blended with words in its English
  description (fluffy, gentle … / hard, harsh …).
- sound/manner: its "sounds" category and sound words in its description
  (ring, bang, cry …) pull it up; texture, light, movement and faces pull it down.
- the band: feelings and body states that are neither a sound nor a look
  (イライラ, ズキズキ), and words the rules above can't place.
Then nearby dots are pushed apart a little so they don't sit on each other.

Run from the repository root:  python3 WordBank/tools/build_sensemap.py
"""
import glob
import hashlib
import json
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "MATOPE", "Resources", "Data", "sensemap.json")

# Hand placements win over the rules: "id": [x, y, "f" or "o"].
OVERRIDES = {}

VOICED = set("がぎぐげござじずぜぞだぢづでどばびぶべぼゔ")
P_ROW = set("ぱぴぷぺぽ")
HARD = set("かきくけこたちつてと")
S_ROW = set("さしすせそ")
SOFT = set("はひふへほまみむめもなにぬねのやゆよわを")
R_ROW = set("らりるれろ")
VOWELS = set("あいうえお")

SOFT_WORDS = ["soft", "fluffy", "gentle", "gently", "smooth", "light", "quiet", "quietly", "tender",
              "warm", "calm", "airy", "silky", "fuzzy", "plump", "squishy", "springy", "relaxed",
              "slow", "slowly", "sleepy", "drowsy", "faint", "dreamy", "loose", "melting", "mild",
              "fluttering", "floating", "lazy", "cozy", "cosy", "glow", "peaceful", "wobbly", "jiggly"]
HARD_WORDS = ["hard", "rough", "heavy", "heavily", "loud", "loudly", "sharp", "crash", "harsh", "stiff",
              "violent", "violently", "rattling", "rattle", "bang", "thud", "crack", "grinding", "jagged",
              "rigid", "tough", "forceful", "fierce", "angry", "strong", "strongly", "gritty", "clatter",
              "slam", "smash", "pound", "pounding", "crunch", "crunchy", "tense", "glaring", "blunt"]
SOUND_WORDS = ["sound", "sounds", "noise", "noisy", "ring", "rings", "ringing", "bark", "barking", "cry",
               "crying", "cries", "rattle", "rattling", "clatter", "bang", "jangle", "snort", "laugh",
               "laughing", "voice", "rumble", "rumbling", "crash", "thud", "knock", "knocking", "tap",
               "tapping", "chirp", "chirping", "buzz", "buzzing", "click", "clink", "splash", "pop",
               "boom", "whistle", "hum", "humming", "roar", "squeak", "creak", "creaking", "meow",
               "moo", "quack", "tweet", "sizzle", "sizzling", "ding", "dong", "clap", "snore",
               "snoring", "slurp", "gulp", "crunch", "rustle", "rustling", "drip", "patter", "honk",
               "beep", "shout", "scream", "sob", "giggle", "chuckle", "whisper", "murmur", "croak"]
MANNER_CATS = {"texture": 0.22, "light": 0.3, "movement": 0.18, "facial-expressions": 0.25, "food": 0.08}


def hira(text):
    out = []
    for ch in text:
        code = ord(ch)
        out.append(chr(code - 0x60) if 0x30A1 <= code <= 0x30F6 else ch)
    return "".join(out)


def words_of(text):
    return re.findall(r"[a-z]+", text.lower())


def unit(word_id, salt):
    """Stable pseudo-random number in [0, 1) for a word."""
    digest = hashlib.sha1(f"{word_id}:{salt}".encode()).hexdigest()
    return int(digest[:8], 16) / 0xFFFFFFFF


def hardness(item):
    kana = [c for c in hira(item["japanese"]) if c not in "っゃゅょぁぃぅぇぉーんッ"]
    score, count = 0.0, 0
    for c in kana:
        if c in VOICED:
            score += 1.0
        elif c in HARD:
            score += 0.45
        elif c in P_ROW:
            score += 0.05
        elif c in S_ROW:
            score -= 0.15
        elif c in R_ROW:
            score -= 0.3
        elif c in SOFT:
            score -= 0.65
        elif c in VOWELS:
            score -= 0.35
        else:
            continue
        count += 1
    phonetic = score / count if count else 0.0          # about -0.65 … 1.0
    phonetic = (phonetic + 0.65) / 1.65                  # 0 … 1
    if "っ" in item["japanese"] or "ッ" in item["japanese"]:
        phonetic += 0.05                                 # a clipped ending sounds firmer

    text = " ".join(f"{m.get('translation', '')} {m.get('description', '')}" for m in item.get("meanings", []))
    tokens = words_of(text)
    soft_hits = sum(t in SOFT_WORDS for t in tokens)
    hard_hits = sum(t in HARD_WORDS for t in tokens)
    semantic = 0.5 + 0.18 * (hard_hits - soft_hits)
    semantic = max(0.0, min(1.0, semantic))
    known = soft_hits + hard_hits > 0
    value = 0.62 * phonetic + 0.38 * semantic if known else phonetic
    return max(0.0, min(1.0, value)), known or count > 0


def soundness(item):
    """1 = clearly a sound, 0 = clearly a look or a manner."""
    cats = set(item.get("categoryIds", []))
    text = " ".join(f"{m.get('translation', '')} {m.get('description', '')}" for m in item.get("meanings", []))
    tokens = words_of(text)
    hits = sum(t in SOUND_WORDS for t in tokens)
    value = 0.5
    if "sounds" in cats:
        value += 0.18
    value += min(hits, 3) * 0.12
    for cat, pull in MANNER_CATS.items():
        if cat in cats:
            value -= pull
    return max(0.0, min(1.0, value)), hits


def in_band(item, hits):
    cats = set(item.get("categoryIds", []))
    inner = cats & {"emotions", "body"}
    outer = cats & {"texture", "light", "food", "nature", "facial-expressions"}
    return bool(inner) and not outer and hits == 0


def load_items():
    items = {}
    files = [os.path.join(ROOT, "MATOPE", "Resources", "Data", "onomatopoeia.json")]
    files += sorted(glob.glob(os.path.join(ROOT, "WordBank", "vol*.json")))
    for path in files:
        data = json.load(open(path, encoding="utf-8"))
        for item in (data["items"] if isinstance(data, dict) else data):
            items.setdefault(item["id"], item)
    return items


def spread(values):
    """Blend raw values with their rank so dots fill the whole width."""
    order = sorted(range(len(values)), key=lambda i: values[i])
    ranked = [0.0] * len(values)
    for rank, i in enumerate(order):
        ranked[i] = rank / max(len(values) - 1, 1)
    return [0.45 * v + 0.55 * r for v, r in zip(values, ranked)]


def relax(points, min_dist, rounds=40):
    """Push dots that sit too close apart (a simple grid-based repulsion)."""
    for _ in range(rounds):
        grid = {}
        for i, (x, y) in enumerate(points):
            grid.setdefault((int(x / min_dist), int(y / min_dist)), []).append(i)
        moved = False
        for i, (x, y) in enumerate(points):
            gx, gy = int(x / min_dist), int(y / min_dist)
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    for j in grid.get((gx + dx, gy + dy), []):
                        if j <= i:
                            continue
                        ox, oy = points[j]
                        vx, vy = ox - x, oy - y
                        d = (vx * vx + vy * vy) ** 0.5
                        if d < min_dist:
                            if d < 1e-6:
                                vx, vy, d = 1e-3, 0.0, 1e-3
                            push = (min_dist - d) / 2
                            ux, uy = vx / d * push, vy / d * push
                            points[i] = (x - ux, y - uy)
                            points[j] = (ox + ux, oy + uy)
                            x, y = points[i]
                            moved = True
        points[:] = [(min(max(x, 0.02), 0.98), min(max(y, 0.03), 0.97)) for x, y in points]
        if not moved:
            break


def main():
    items = load_items()
    field, band = [], []
    for word_id, item in items.items():
        hard, has_signal = hardness(item)
        sound, hits = soundness(item)
        if in_band(item, hits) or not has_signal:
            band.append((word_id, hard, unit(word_id, "band-y")))
        else:
            field.append((word_id, hard, 1.0 - sound))

    out = {}
    for group, zone, min_dist in ((field, "f", 0.017), (band, "o", 0.03)):
        if not group:
            continue
        xs = spread([h + (unit(i, "x") - 0.5) * 0.04 for i, h, _ in group])
        ys = spread([y + (unit(i, "y") - 0.5) * 0.06 for i, _, y in group])
        pts = [(0.04 + 0.92 * x, 0.04 + 0.92 * y) for x, y in zip(xs, ys)]
        relax(pts, min_dist)
        for (word_id, _, _), (x, y) in zip(group, pts):
            out[word_id] = [round(x, 4), round(y, 4), zone]
    out.update(OVERRIDES)

    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"version": 1, "points": dict(sorted(out.items()))}, f, ensure_ascii=False,
                  separators=(",", ":"))
        f.write("\n")
    print(f"{len(out)} words placed: {len(field)} in the field, {len(band)} in feelings & other → {OUT}")


if __name__ == "__main__":
    main()
