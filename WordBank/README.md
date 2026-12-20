# Word Bank（4,500語に向けた語のストック）

アプリに入っていない語を、100語ずつの「巻（volume）」として貯めておく場所です。初回リリースはアプリ内の100語（`MATOPE/Resources/Data/onomatopoeia.json`）で、ここにある語はまだアプリに入りません（このフォルダはアプリに同梱されません）。

## ファイル

| 場所 | 中身 |
|---|---|
| `source/volNNN.txt` | 語の原稿（1行1語。意味・例文・絵の内容） |
| `volNNN.json` | 原稿から作ったアプリ用データ（配色・書体・構図・課金パック付き） |
| `../ArtworkPrompts/briefs/volNNN.json` | その巻のイラストの画風指定 |
| `../ArtworkPrompts/volumes/volNNN.md` | その巻のイラスト指示文（コピペ用） |
| `tools/make_volume.py` | 原稿 → データ・画風指定を作る |
| `tools/merge_volume.py` | 巻をアプリに入れる（リリース時） |
| `tools/styles.py` | 画風の一覧（60種類） |

## 原稿の書き方（`source/volNNN.txt`）

```
日本語 | ROMAJI | カテゴリー,カテゴリー | 意味 | [意味 ...] | 絵の内容（英語） | ムード | 絵の要約（日本語）
```

意味は `英訳 ~ 説明 ~ 日本語の例文 ~ 例文の英訳`。意味が複数あれば ` | ` で並べます。

## 手順

```bash
python3 WordBank/tools/make_volume.py 3      # source/vol003.txt → vol003.json と画風指定
python3 ArtworkPrompts/build_prompts.py      # 指示文を作り直す
python3 WordBank/tools/merge_volume.py 3     # リリースするとき：アプリに入れる
```

- 配色・書体・構図・画風は規則で自動的に割り当てます（背景色は全語で重複なし、文字のコントラストを確保、隣り合う語は画風が違う）。気に入らない語は `volNNN.json` を直接直せます。
- 同じ語が二度入るとエラーで止まります。
- `merge_volume.py` は巻の語をアプリのデータに足し、課金パック（Vol. N）と仮の商品ID `com.benkeicreate.matope.volN` を `monetization.json` に追加します。App Store Connect でその商品を作ってください。

## 進み具合

| 巻 | 語数 | 状態 |
|---|---|---|
| アプリ内 | 100 | アプリに収録 |
| vol002 | 100 | ストック |
| vol003 | 100 | ストック |
| vol004 | 100 | ストック |
| vol005 | 100 | ストック |
| vol006 | 100 | ストック |
| vol007 | 100 | ストック |
| vol008 | 100 | ストック |
| vol009 | 100 | ストック |
| vol010 | 100 | ストック |
| vol011 | 100 | ストック |
| vol012 | 100 | ストック |
| vol013 | 100 | ストック |
| vol014 | 100 | ストック |
| vol015 | 100 | ストック |
| vol016 | 100 | ストック |
| vol017 | 100 | ストック |
| vol018 | 100 | ストック |
| vol019 | 100 | ストック |
| vol020 | 100 | ストック |
| vol021 | 100 | ストック |
| vol022 | 100 | ストック |
| vol023 | 100 | ストック |
| vol024 | 100 | ストック |
| vol025 | 100 | ストック |
| vol026 | 100 | ストック |
| vol027 | 100 | ストック |
| vol028 | 100 | ストック |
| vol029 | 100 | ストック |
| vol030 | 100 | ストック |
| vol031 | 101 | ストック |

合計 3101 語 / 目標 4,500 語
