# MATOPE（マトペ）

**Feel Japanese beyond words.**

日本語のオノマトペを、一語一デザインのアートとして眺める英語圏向け iOS アプリ（SwiftUI）。

> データは **200語** です（最初の60語は無料、61〜100語目は課金パック Vol.1、101〜200語目は Vol.2 で解放）。イラストは 00001〜00098 と 00100〜00160 が入っています（00099 と 00161〜00200 は未制作）。ファイルがない語は全語共通の仮の絵を出しています（背景色・文字色・書体・構図は語ごとに別）。イラストの指示文は `ArtworkPrompts/prompts.md` にあります。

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

画面下に広告バー（今はプレースホルダー）があり、表示中の語の色になじむように色が変わります。左上には「No. 012 / 100」のような図録風の番号が出ます。ギャラリーでは、まだ見ていない語の名前の横に小さな点が付きます。

## フォルダ構成

```
MATOPE/
├── MATOPE.xcodeproj
├── MATOPE.storekit            ← ローカル課金テスト用
└── MATOPE/
    ├── MATOPEApp.swift
    ├── Models/                ← Onomatopoeia, Meaning, ArtDirection, WordCategory, MonetizationConfig
    ├── Views/                 ← 鑑賞・詳細・ギャラリー・コレクション・課金・設定・共有画像
    │   └── Components/        ← ArtworkView, PlaceholderArtwork（仮アート）, AdBannerSlot, Theme
    ├── ViewModels/            ← AppModel, GalleryViewModel
    ├── Services/              ← AssetLocator, ArtworkProvider, PronunciationService,
    │                             UserLibraryStore, PurchaseManager, AdService, ShareImageService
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

## 課金（語彙が増える）

- StoreKit 2。設定は `Resources/Data/monetization.json`
- 語に `"packId": "vol1"` を付けると（今は鑑賞順の61〜100語目が `vol1`、101〜200語目が `vol2`）、その語は購入まで鍵付き（ぼかし表示＋課金画面へ）
- 商品は買い切り（Non-Consumable）。`packIds: ["*"]` は全語を解放
- **商品IDは仮**（`com.benkeicreate.matope.vol1` / `.complete`）。App Store Connect で同じIDの商品を作るか、作ったIDに書き換える
- 価格は App Store Connect 側で決めます（`MATOPE.storekit` の価格はテスト用の仮）
- 有料コンテンツを出す前に、App Store Small Business Program の加入状況と条件を確認

## 広告（画面下のバー）

- 今はプレースホルダー表示。`monetization.json` の `ads` で表示／非表示、購入者に隠すかどうか（`hideForPurchasers`）を切り替え
- 広告SDK（例：Google AdMob）を入れるときは：
  1. Swift Package Manager で SDK を追加
  2. `AdBannerProvider` に準拠した型を作り、SDK のバナーを `AnyView` で返す
  3. 起動時に `AdService.provider = それ` を設定し、`bannerUnitID` を実際の広告ユニットIDに
  4. SDK が求める Info.plist の項目（AdMob なら `GADApplicationIdentifier`、`SKAdNetworkItems` など）を追加。ATT の許可文言は追加済みで、`AdService.provider` を設定すると、スタート画面のあとに一度だけ許可を尋ねます
  5. App Store Connect のプライバシー情報（App Privacy）を広告に合わせて更新

## 設定画面とアプリ情報（`app.json`）

ギャラリーとコレクションの右上の歯車から開きます。表示順、スタート画面、発音（タップで発音・マナーモード・速さ）、触覚、動きを減らす、外観（システム／ライト／ダーク）、購入の復元、お問い合わせ、評価、共有、プライバシーポリシー、利用規約、謝辞、データのリセット、バージョン。

お問い合わせ先や各種URLは `Resources/Data/app.json` に書きます（Swift の変更は不要）。空欄の項目は設定画面に出ません。審査前に `privacyPolicyURL` と `supportEmail` は必ず埋めてください。

売れているアプリの品質項目と、入れたもの・入れなかったもの・オーナーの作業は [`docs/QUALITY_CHECKLIST.md`](docs/QUALITY_CHECKLIST.md) にまとめています。

## 端末に保存するもの

お気に入り、最後に見た語、見た語、表示順（Curated / Catalogue No. / Shuffle）、音声・触覚・外観などの設定、評価ダイアログを出したバージョン。再起動しても前回の語から再開します。アカウント・サーバーは不要。プライバシーマニフェスト（`PrivacyInfo.xcprivacy`）は「トラッキングなし・収集データなし」で同梱。

## まだ残っていること

- [x] Xcode でのビルド確認（エラー・警告なし、シミュレーターで起動確認済み）
- [ ] 実機テスト
- [ ] 200語の内容確認と本番イラストの残り（00099、00161〜00200。指示文は `ArtworkPrompts/prompts.md` と `ArtworkPrompts/volumes/vol002.md`）
- [ ] 合成音声のイントネーションを実機で確認（必要なら録音した音声に差し替え）
- [ ] App Store Connect で課金商品を作成し、IDを `monetization.json` に反映
- [ ] 広告SDKの導入と広告アカウントの設定
- [x] `app.json` にお問い合わせメール・プライバシーポリシーURL・サイトURLを記入（仮。GiveTeX の `apps/matope/` ページは未公開。公開して開けることを確認してから申請）
- [ ] `app.json` に App Store ID を記入（App Store Connect で登録後に発行）
- [ ] アプリアイコンの本番デザイン（今は仮）
