# イラスト用 画像生成指示文（MATOPE）

一語一デザイン。オノマトペごとに画風・モチーフ・構図・印象を変え、色はアプリ側の配色（`onomatopoeia.json`）に合わせます。

**背景は透過が基本です。** アプリが語ごとの背景色を描くので、画像はモチーフだけを切り抜いた透過PNGで作ります（透過できないツール向けに、背景色ベタ塗りの代わりの指示も各語に付けています）。

## ファイル

| ファイル | 中身 | 編集する？ |
|---|---|---|
| `base.json` | **定数**：全イラスト共通のルール（正方形1600px、文字なし、背景色、模倣禁止など）とネガティブ指示 | たまに |
| `briefs.json` | **変数**：イラスト1枚ごとの画風・モチーフ・構図・ムード | 語を足すたび |
| `build_prompts.py` | 上の2つと語の配色を組み合わせて指示文を作るスクリプト | しない |
| `prompts.md` | 生成された指示文（人が読んでコピペする用） | しない（生成物） |
| `prompts.json` | 同じ内容の機械用（一括生成パイプライン用） | しない（生成物） |
| `brief_writer_prompt.md` | 新しい語の `briefs.json` をAIに書かせるための指示文 | たまに |

## 使い方

1. `prompts.md` を開き、語の **Prompt** を画像生成AIに貼る（**Negative** は対応するツールなら別欄へ）
2. できた画像を確認（背景がきちんと透過しているか、輪郭にふちが残っていないか、文字が入っていないか、他の語と画風がかぶっていないか）
3. `MATOPE/Resources/Artwork/<artwork>.webp` として保存（例 `00001_01.webp`）
   - 1600×1600、透過を保ったまま webp に変換（例：`cwebp -q 85 -alpha_q 100 in.png -o 00001_01.webp`）
4. アプリを再ビルドすると、その語だけ本番イラストに替わります（コード変更なし）

## 語を増やすとき（100語 → 2,500語）

1. `MATOPE/Resources/Data/onomatopoeia.json` に語を追加（配色もここで決める）
2. `brief_writer_prompt.md` の指示文で、新しい語の brief をAIに書かせて `briefs.json` に追加
3. `python3 ArtworkPrompts/build_prompts.py` を実行 → `prompts.md` / `prompts.json` が更新
   - brief がない語、鑑賞順で隣り合う語が同じ画風のときは WARNING が出ます

意味が複数ある語は、意味ごとに brief を分けます（例：ゴロゴロ = `00003_01` 雷 / `00003_02` 転がる / `00003_03` のんびり。画風はそろえて続きもの感を出す）。

## 画風ライブラリ（割り当ての目安）

同じ画風を使ってよいのは、鑑賞順で離れた語どうしだけ。迷ったら「その音や感触を、どの素材・技法がいちばん直感的に伝えるか」で選びます。

| 画風（style キー） | 向いている語 |
|---|---|
| faceted-glass-3d（ガラス・プリズム3D） | 光、きらめき |
| chrome-3d（金属3D） | 光沢、清潔、新品 |
| glossy-ceramic-minimal-3d（陶器3D） | なめらか、すべる |
| isometric-low-poly（ローポリ） | 歯ごたえ、テンポよく進む |
| claymation（粘土） | 体の感覚、空腹、ぷにぷに |
| macro-food-photo（料理マクロ写真） | 食感、湯気、とろける |
| pastel-airbrush（パステルのエアブラシ） | ふわふわ、軽い、甘い |
| needle felt / wool-felt-embroidery（羊毛・刺しゅう） | 温かい、やさしい |
| layered-paper-cut（切り紙） | 高揚、お祝い、はずむ |
| linocut-print（リノカット） | 鼓動、強い感情、衝撃 |
| two-color-risograph（リソグラフ） | 音、ゴロゴロ・ドンドン系 |
| pop-art-halftone（ポップアート） | 勢い、飲む・食べる音 |
| mid-century-flat-vector（フラットベクター） | 表情、笑顔 |
| crosshatch-ink（ペン画） | ずるい表情、皮肉 |
| jittery-boiling-line（震える線） | 落ち着かない、そわそわ |
| expressionist-crayon（クレヨン殴り描き） | いらだち、混乱 |
| wet-on-wet-watercolor（にじむ水彩） | 雨、水、流れ |
| soft-graphite（鉛筆画） | 静か、しっとり、さびしい |
| dreamy-gouache-night（ガウッシュ） | 眠い、夜、夢 |
| pressed-botanical-collage（押し花） | ひらひら、そよぐ |
| ほかの候補 | ピクセルアート、ステンドグラス、木版の多色刷り、チョークアート、ネオン管、シルエット切り絵、ブループリント図面、インフォグラフィック、モザイクタイル、膨らんだビニール3D、アクリル厚塗り、木彫り、刺し子風の線 など |

※ 実在の作家・作品・キャラクター名は指示文に入れないこと（`base.json` のルールでも禁止しています）。
