# MATOPE（マトペ）

**Feel Japanese beyond words.**

日本語のオノマトペを、一語一デザインのアートとして眺める英語圏向け iOS アプリ（SwiftUI）。

> データは **200語** です（最初の100語は無料。101語目からは、リワード動画か「全部開く」の買い切りで解放）。イラストは 00099 以外の199語分が入っています（00099 バラバラのみ未制作）。ファイルがない語は全語共通の仮の絵を出しています（背景色・文字色・書体・構図は語ごとに別）。イラストの指示文は `ArtworkPrompts/prompts.md` にあります。

---

## 開き方・動かし方

1. **Xcode 16 以降**で `MATOPE.xcodeproj` を開く（iOS 17 以上が対象）
2. ターゲット **MATOPE → Signing & Capabilities → Team** に自分のチームを設定
   - Bundle ID は仮で `com.benkeicreate.matope`。必要なら変更
3. iPhone シミュレーターか実機を選んで ▶︎ Run

課金の動作確認は、同梱の `MATOPE.storekit`（ローカル用のテスト商品）を使います。
共有スキームに設定済みですが、反映されていなければ
**Product → Scheme → Edit Scheme → Run → Options → StoreKit Configuration** で `MATOPE.storekit` を選んでください。

## 操作

起動すると短いアニメーション（いくつかの語の色が切り替わり、MATOPE の文字が1文字ずつ落ちてくる）のあとスタート画面になり、タップかスワイプで最後に見ていた語から鑑賞が始まります。

| 操作 | 動き |
|---|---|
| 左右スワイプ | 前後の語へ |
| イラスト／文字をタップ | 発音を再生。英語の意味が2秒ほどふっと出て消える（控えめなアニメーションと軽い振動付き） |
| 上スワイプ | 意味・ニュアンス・例文・カテゴリーの詳細 |
| 長押し | Add to Favorites / Share Artwork / Save Image（それぞれ 1:1 と 9:16） |
| 右上 ♡ | お気に入りコレクション |
| 右上 ▦ | ギャラリー（カテゴリー絞り込み、日本語・ローマ字・英語で検索、シャッフル、設定） |
| 下に引く | その語の関連する語（聞き比べの組と関連語）が上から下りてくる。ない語は上にうっすら一言 |
| 右上 六角の点 | 感覚マップ（音↔様子・やわらか↔かたいの地図。点を1回で名前、2回でその語へ。語を開くと点が灯って育つ） |
| 右下の共有ボタン | 1回で絵＋語＋リンクを共有（正方形）。長押しでストーリーサイズや画像保存。詳細画面の共有ボタンも同じ |
| 詳細画面の手のボタン | その語の振動（ドキドキは鼓動など、語ごとに違う） |
| 詳細画面「Compare」 | ゛゜だけ違う語の聞き比べ（キラキラ／ギラギラなど）。一覧はギャラリーの「…」→ Sound Pairs |

ウィジェット（今日の1語）とiMessageステッカーもあります。Xcodeでのターゲット追加の手順と、5つの新機能の説明は `docs/NEW_FEATURES.md`。

鍵付きの語には「UNLOCK」と「FREE · 2 WORDS」（リワード動画）のボタンが出ます。左上には「No. 012 / 200」のような図録風の番号が出ます。ギャラリーでは、まだ見ていない語の名前の横に小さな点が付きます。

## フォルダ構成

```
MATOPE/
├── MATOPE.xcodeproj
├── MATOPE.storekit            ← ローカル課金テスト用
├── Config/MATOPE-Info.plist    ← AdMob のアプリID・SKAdNetwork
└── MATOPE/
    ├── MATOPEApp.swift
    ├── Models/                ← Onomatopoeia, Meaning, ArtDirection, WordCategory, MonetizationConfig
    ├── Views/                 ← 鑑賞・詳細・ギャラリー・コレクション・課金・設定・共有画像
    │   └── Components/        ← ArtworkView, PlaceholderArtwork（仮アート）, Theme
    ├── ViewModels/            ← AppModel, GalleryViewModel
    ├── Services/              ← AssetLocator, ArtworkProvider, PronunciationService,
    │                             UserLibraryStore, PurchaseManager, RewardedAdService（AdMob）, ShareImageService
    ├── Resources/
    │   ├── Data/              ← onomatopoeia.json, categories.json, monetization.json
    │   ├── Artwork/           ← 00001_01.webp など
    │   ├── Audio/             ← 00001.m4a など
    │   └── Fonts/             ← Google Fonts（OFL ライセンス同梱）
    └── Assets.xcassets/
```

Xcode 16 の「同期フォルダ」方式なので、`MATOPE/` 以下にファイルを置くだけでビルドに入ります（プロジェクトファイルの編集は不要）。

## 語・イラスト・音声の追加（Swift の変更は不要）

- **語**：`Resources/Data/onomatopoeia.json` の `items` に追加。配列の順番＝鑑賞順で、ID（`00001`〜）とは独立
- **イラスト**：`Resources/Artwork/` に `artwork` の値と同じ名前で置く（例 `00021_01.webp`。背景透過の webp/png 推奨）。ファイルがあればそれを表示し、なければ共通の仮の絵
- **音声**：`Resources/Audio/` に `audio` の値と同じ名前で置く（例 `00021.m4a`）。なければ日本語の合成音声（ja-JP）で読み上げ
- **意味が複数**：`meanings` に複数書く（例：ゴロゴロ＝雷・転がる・のんびり）。意味ごとの絵は `meanings[].artwork`、追加の絵は `artworks`

### イラストの指示文

本番イラスト用の画像生成指示文は `ArtworkPrompts/` にあります（語ごとに画風を変えた指示文と、共通ルール、語を増やすときの手順）。詳しくは `ArtworkPrompts/README.md`。

### 一語一デザインの指定（`style`）

```json
"style": {
  "typeface": "gothic",      // gothic / mincho / rounded
  "layout": "center",        // center / left / overlap / low
  "accentColor": "#FFD86B",
  "tracking": 2
}
```

背景色・文字色（`backgroundColor` / `primaryTextColor` / `secondaryTextColor`）と合わせて、語ごとに色・書体・構図・印象を変えられます。

## フォント（Google Fonts / SIL Open Font License 1.1）

| 用途 | フォント |
|---|---|
| オノマトペ（力強い） | Zen Kaku Gothic New Black |
| オノマトペ（文学的） | Zen Old Mincho Black |
| オノマトペ（やわらか） | Zen Maru Gothic Black |
| 日本語の例文 | Zen Kaku Gothic New Medium |
| 英語の意味・見出し | Instrument Serif（Regular / Italic） |
| ローマ字・小さな文字 | Space Mono（Regular / Bold） |

ライセンス文は `Resources/Fonts/OFL-*.txt` に同梱。フォントは起動時に自動登録されます（Info.plist の編集不要）。

## 収益化（無料枠・リワード動画・課金）

しくみとオーナーの作業（AdMob、App Store Connect）は [`docs/MONETIZATION.md`](docs/MONETIZATION.md) にまとめています。

- 最初の100語は無料。リワード動画を1回見ると2語（1語目は見ている語）が永久に開く。動画は1日5本まで
- 広告は Google AdMob。ユーザーがボタンを押したときだけ再生するリワード動画と、画面下の広告バー（何か購入した人には出さない。`monetization.json` の `banner` で切り替え）
- 課金は StoreKit 2。売るのは「全部開く」の買い切り1つ（本編すべて＋広告なし）。巻ごとのパックとMATOPE Plus（月額・年額）は設定に残してオフ
- 数や商品は `Resources/Data/monetization.json` で変更（Swift の変更は不要）
- AdMob のアプリIDはビルド設定 `ADMOB_APP_ID`（`Config/MATOPE-Info.plist` に入る）、リワード・バナーの広告ユニットIDは `monetization.json`。どちらも本番IDを設定済みで、Debug ビルドは常にテスト広告

## 設定画面とアプリ情報（`app.json`）

ギャラリーとコレクションの右上の歯車から開きます。表示順、スタート画面、発音（タップで発音・マナーモード・速さ）、触覚、動きを減らす、外観（システム／ライト／ダーク）、購入の復元、お問い合わせ、評価、共有、プライバシーポリシー、利用規約、謝辞、データのリセット、バージョン。

お問い合わせ先や各種URLは `Resources/Data/app.json` に書きます（Swift の変更は不要）。空欄の項目は設定画面に出ません。審査前に `privacyPolicyURL` と `supportEmail` は必ず埋めてください。

売れているアプリの品質項目と、入れたもの・入れなかったもの・オーナーの作業は [`docs/QUALITY_CHECKLIST.md`](docs/QUALITY_CHECKLIST.md) にまとめています。

## 端末に保存するもの

お気に入り、最後に見た語、見た語、表示順（Curated / Catalogue No. / Shuffle）、音声・触覚・外観などの設定、評価ダイアログを出したバージョン。再起動しても前回の語から再開します。アカウント・サーバーは不要。プライバシーマニフェスト（`PrivacyInfo.xcprivacy`）は「トラッキングなし・収集データなし」で同梱。

## まだ残っていること

- [x] Xcode でのビルド確認（エラー・警告なし、シミュレーターで起動確認済み）
- [ ] 実機テスト
- [ ] 200語の内容確認と本番イラストの残り（00099 バラバラのみ。指示文は `ArtworkPrompts/prompts.md`）
- [ ] 合成音声のイントネーションを実機で確認（必要なら録音した音声に差し替え）
- [ ] App Store Connect で課金商品を作成し、IDを `monetization.json` に反映（`docs/MONETIZATION.md`）
- [ ] AdMob の同意メッセージ（GDPR）の公開と支払い情報の登録
- [x] `app.json` にお問い合わせメール・プライバシーポリシーURL・サイトURLを記入（仮。GiveTeX の `apps/matope/` ページは未公開。公開して開けることを確認してから申請）
- [ ] `app.json` に App Store ID を記入（App Store Connect で登録後に発行）
- [ ] アプリアイコンの本番デザイン（今は仮）
