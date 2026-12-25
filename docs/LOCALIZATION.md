# 多言語（スペイン語・ポルトガル語・繁体字中国語・フランス語）

2026-12-25 から、意味・説明・例文の訳と画面の文字がスペイン語（`es`）、ブラジルポルトガル語（`pt-BR`）、繁体字中国語（`zh-Hant`、台湾・香港向け）、フランス語（`fr`）でも出ます。日本語のオノマトペと日本語の例文・ローマ字はどの言語でも同じです。

## 2つの「言語」

| | 決め方 | 中身 |
|---|---|---|
| 意味の言語（`MeaningLanguage`） | 初回はiPhoneの言語から自動（スペイン語→`es`、ポルトガル語なら国を問わず`pt-BR`、フランス語→`fr`、繁体字の中国語（台湾・香港・マカオ含む）→`zh-Hant`、簡体字の中国語とそれ以外は英語）。初回起動時だけ画面下に「Meanings in Español · Change」が出て1タップで変えられる。設定 › Language › Meanings でいつでも変更 | 語の訳（大きい一言）、説明、例文の訳 |
| 画面の言語 | iPhoneの言語（iOSの 設定 › MATOPE › 言語 でアプリだけ変えることも可）。設定画面の「App Language」からそこへ飛べる | ボタン・見出し・案内文、カテゴリ名、課金画面の商品説明 |

## ファイル

| 場所 | 中身 |
|---|---|
| `WordBank/i18n/<言語>/vol001.json`〜`vol025.json` | 本編2,500語の訳（vol001 = アプリの1〜100語）。`source` は訳した時点の英語の一言で、英語を直すと `check` が知らせる |
| `WordBank/packs/<パック>/i18n/<言語>.json` | 方言・漢語パックの訳（地域名 `region`、用例 `phrase` の訳も） |
| `MATOPE/Resources/Data/meanings.<言語>.json` | アプリに入っている語の分だけ集めたもの（`i18n.py build` で作る。手で直さない） |
| `MATOPE/Localizable.xcstrings` | 画面の文字（String Catalog） |
| `MATOPE/InfoPlist.xcstrings` | 写真・トラッキングの許可を求める文 |
| `Extensions/MATOPEWidget/Localizable.xcstrings`、`Extensions/MATOPEStickers/Localizable.xcstrings` | ウィジェットとステッカーの文字 |
| `categories.json` の `names`、`monetization.json` の各商品の `localized` | カテゴリ名と商品の見出し・説明 |

## 道具

```bash
python3 WordBank/tools/i18n.py check     # 全語・全意味がそろっているか、空欄や英語の変更がないか
python3 WordBank/tools/i18n.py build     # meanings.<言語>.json を作り直す
```

- `merge_volume.py` で巻をアプリに入れると、最後に `build` も走ります。
- 英語の意味や例文を直したら、その語の訳も直して `check` を通してください。
- 新しい商品を `merge_volume.py` が足すときは、スペイン語・ポルトガル語の見出しも一緒に入ります。

## 言語を足す（タイ語・韓国語など）

1. `python3 WordBank/tools/i18n.py export /tmp/src` で英語の元を書き出し、`WordBank/i18n/<コード>/` に同じ形で訳を置く（コード例：`th`、`ko`）。パックは `packs/<パック>/i18n/<コード>.json`
2. `i18n.py` の `LANGUAGES` にコードを足し、`check <コード>` → `build`
3. `MATOPE/Models/MeaningLanguage.swift` に case を1つ足す（表示名と `fromDevice` の言語コード）
4. Xcode で String Catalog に言語を足して画面の文字を訳す（プロジェクトの Localizations にも追加）
5. フォント：今の欧文フォント（Instrument Serif、Space Mono）は中国語・タイ語の文字を持たないので、その文字はiOSのシステムフォント（繁体字なら PingFang TC）で表示される。見た目を揃えるなら Noto Serif TC / Noto Sans Thai などを足す

## App Store Connect（オーナー作業）

- 「App情報」でスペイン語（メキシコ／スペイン）、ポルトガル語（ブラジル）、中国語（繁体字）、フランス語（フランス／カナダ）を追加し、名前・サブタイトル・説明・キーワード・スクリーンショットを入れる
- アプリ内課金の各商品にも同じ言語の表示名・説明を足す（アプリ内の見出しは `monetization.json`、App Store の購入シートは App Store Connect の文が出る）
