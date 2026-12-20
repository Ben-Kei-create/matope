#!/usr/bin/env python3
"""Rewrites the progress table at the end of WordBank/README.md."""
import glob, json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
app = json.load(open(ROOT / "MATOPE/Resources/Data/onomatopoeia.json", encoding="utf-8"))["items"]
rows = [f"| アプリ内 | {len(app)} | アプリに収録 |"]
total = len(app)
app_ids = {w["id"] for w in app}
for f in sorted(glob.glob(str(ROOT / "WordBank" / "vol*.json"))):
    v = json.load(open(f, encoding="utf-8"))
    n = len([w for w in v["items"] if w["id"] not in app_ids])
    total += n
    rows.append(f"| {Path(f).stem} | {len(v['items'])} | {'アプリに収録済み' if v.get('status') == 'released' else 'ストック'} |")
p = ROOT / "WordBank" / "README.md"
s = p.read_text(encoding="utf-8").split("## 進み具合")[0]
s += "## 進み具合\n\n| 巻 | 語数 | 状態 |\n|---|---|---|\n" + "\n".join(rows) + f"\n\n合計 {total} 語（2,500語で追加は終了）\n"
p.write_text(s, encoding="utf-8")
print("total", total)
