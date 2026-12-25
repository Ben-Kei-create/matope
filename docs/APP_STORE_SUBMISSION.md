# App Store 申請の文面（MATOPE 1.0）

プライバシーポリシー、App Store Connect（ASC）の「Appのプライバシー」回答、App内課金の表示名と説明文、ポリシーを載せる場所の案をまとめたものです。すべて下書きで、公開・申請・設定変更はまだしていません。

- ポリシー本文：`docs/privacy-policy.en.md`（英語・審査用の本命）、`docs/privacy-policy.ja.md`（日本語）
- 確認した時点のコード：main `1a93bc5`（2026-12-20）。2026-12-25 に新機能（感覚マップ・振動・聞き比べ・ウィジェット・ステッカー）を含めて見直し、7・8章を追加

---

## 1. コードで確かめたこと

| 項目 | コードの状態 | 根拠 |
|---|---|---|
| アカウント・自前サーバー | なし。通信するのは Google の広告SDKと Apple の StoreKit だけ | `URLSession` などの自前通信なし |
| 端末内の保存 | お気に入り、見た語、最後に見た語、表示順、読み上げ速度、各種設定、起動回数、初回起動日、評価ダイアログを出した版、リワード視聴回数、無料解放の日数 | `Services/UserLibraryStore.swift`（UserDefaults） |
| 広告 | AdMob のバナー（画面下、購入者には出さない）とリワード動画（押したときだけ、見終わると2語解放） | `monetization.json` の `banner` / `rewarded`、`Views/Components/AdBannerBar.swift`、`Services/RewardedAdService.swift` |
| 広告SDK | Google Mobile Ads 13.x、User Messaging Platform 3.x（SPM） | `project.pbxproj` |
| AdMob ID | アプリID `ca-app-pub-4859622277330192~4416226764`、バナー `…/3161332338`、リワード `…/4310762473`。どちらも `useTestAds: false`（Release は本番広告） | ビルド設定 `ADMOB_APP_ID`、`monetization.json` |
| 起動時の順番 | UMP（法律で必要な地域だけ）→ ATT（1回）→ SDK開始 → 読み込み | `RewardedAdService.prepare` |
| ATT の文言 | 「Your choice decides whether the ads in MATOPE can be personalised. MATOPE works the same either way.」 | `INFOPLIST_KEY_NSUserTrackingUsageDescription` |
| 写真 | 「Save Image」を押したときだけ追加のみ（`.addOnly`）で保存 | `Services/ShareImageService.swift` |
| 読み上げ | 端末内の iOS 音声（AVSpeechSynthesizer）。音声ファイルがあればそれを再生 | `Services/PronunciationService.swift` |
| お問い合わせ | メールアプリを開くだけ。件名・本文に版・機種・iOS版を自動で入れる | `Models/AppInfo.swift` の `contactMail` |
| 課金 | StoreKit 2、非消耗型。購入の確認は端末内 | `Services/PurchaseManager.swift` |
| 収録語 | 200語（1〜100語目は無料、101〜200語目は `vol2`） | `onomatopoeia.json` |
| この版で表示される課金商品 | **「全部開く」の買い切り（`com.benkeicreate.matope.lifetime`）だけ**。本編の鍵付きの語すべて＋広告なし。100語・500語パックは `enabled: false`、Plus は `subscriptionsEnabled: false` | `monetization.json`、`AppModel.offersSomething` |
| プライバシーマニフェスト | アプリ本体は「トラッキングなし・収集なし・UserDefaults（CA92.1）」。広告の分は Google SDK 側のマニフェストが受け持つ | `MATOPE/PrivacyInfo.xcprivacy` |

### 申請前に直したほうがよい点（2026-12-20 修正済み）

1. **設定画面の文言**：「Your Data」の下に「Everything stays on this iPhone. There's no account and nothing is uploaded.」とあります（`Views/SettingsView.swift`）。広告で Google に情報が送られるので「nothing is uploaded」は事実と違い、プライバシーの回答とも食い違います。→「Your favorites and history stay on this iPhone, and there's no account. Ads are provided by Google; see the Privacy Policy.」に変更。
2. **課金商品の説明「each with its own artwork」**：101〜200語目のうち 00161〜00200 のイラストはまだなく、共通の仮の絵が出ます。→ `monetization.json`・`MATOPE.storekit`・課金画面の特典行（`PaywallView.swift`）を「design」に変更。
3. **`docs/MONETIZATION.md` の審査メモの案**が「広告はリワード動画のみ」のままでした。バナーが入ったので、この文書の5章の文面に差し替えました（このコミットで直しています）。

---

## 2. 本人が埋める項目

| 印 | 何を書くか | メモ |
|---|---|---|
| `[[OPERATOR NAME]]` / `[[運営者名]]` | 提供者の名前。個人なら本名、屋号を使うなら屋号 | App Store の「販売元」に出る名前と合わせると自然 |
| `[[SUPPORT EMAIL]]` / `[[お問い合わせ用メールアドレス]]` | 問い合わせ先のメール | `app.json` の `supportEmail` にも同じものを |
| `[[EFFECTIVE DATE]]` / `[[施行日]]` | 公開する日 | |
| `[[OPTIONAL: postal address]]` / `[[任意：住所]]` | 住所 | 書かなくても審査は通るのが普通。載せるかはご判断を |
| `[[OPTIONAL: retention period]]` / `[[任意：保存期間]]` | 問い合わせメールを何か月で消すか | 書かないなら行ごと消す |

ほかにアプリ側で入れるもの（`MATOPE/Resources/Data/app.json`）：`supportEmail`、`privacyPolicyURL`（公開したページのURL）、公開後に `appStoreID`。

---

## 3. ASC「Appのプライバシー」回答案

Google の案内（[App Store data disclosure](https://developers.google.com/admob/ios/privacy/data-disclosure)）と、上のコードの確認にもとづきます。アプリ本体は何も集めないので、回答はほぼ Google Mobile Ads SDK の分です。迷うところは「多めに申告する」側に寄せています（少なく申告すると審査で問題になりやすく、多めは問題になりにくいため）。

**最初の質問「このAppからデータを収集していますか？」→ はい**

| データの種類（ASC の表記） | 収集 | 用途（ASC の選択肢） | ユーザーに紐づく | トラッキングに使用 |
|---|---|---|---|---|
| 位置情報 › おおよその場所（Coarse Location） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| ID › デバイスID（Device ID） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| 使用状況データ › 製品の操作（Product Interaction） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| 使用状況データ › 広告データ（Advertising Data） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| 診断 › クラッシュデータ（Crash Data） | はい | アナリティクス、Appの機能 | いいえ | いいえ |
| 診断 › パフォーマンスデータ（Performance Data） | はい | サードパーティ広告、アナリティクス | いいえ | いいえ |
| 診断 › その他の診断データ（Other Diagnostic Data） | はい | サードパーティ広告、アナリティクス | いいえ | いいえ |

上の表にないもの（連絡先、健康、金融情報、正確な位置、連絡先リスト、ユーザーコンテンツ、閲覧履歴、検索履歴、購入履歴、機密情報など）は「収集しない」。

補足：
- **トラッキング「はい」の理由**：ATT で許可を取り、許可されれば広告識別子を他社のデータと合わせた広告に使えるため。ATT を出すアプリでトラッキング「なし」と答えると食い違いになります。最低限「デバイスID」は「はい」が必須で、残り3つは安全側に寄せた回答です。
- **「ユーザーに紐づく」を「いいえ」にした理由**：MATOPE にはアカウントがなく、運営者は利用者の身元と結びつけません。Google の案内は性能データについて user-associated と書いているので、気になるなら「パフォーマンスデータ」だけ「はい」にしても差し支えありません。
- **購入履歴**：購入は Apple が処理し、確認は端末内だけなので「収集しない」。
- **お問い合わせメール**：利用者が自分で送る任意のメールで、Apple の「任意の開示」の条件（たまに・任意・送信時に本人が分かる）に当てはまるので申告しない、で通常は問題ありません。気になるなら「連絡先情報 › メールアドレス」を「Appの機能」「紐づく：はい」「トラッキング：いいえ」で足してください。
- **確かめ方**：Xcode で Archive したあと、Organizer でアーカイブを右クリック →「Generate Privacy Report」を出すと、Google SDK のマニフェストが申告している種類の一覧が PDF で出ます。上の表と比べて、足りない種類があれば足してください。
- **年齢区分の質問**：広告が入っているので、広告の項目は「あり」で答える。

---

## 4. App内課金の表示名と説明文

ASC の文字数の上限：表示名 30文字、説明 45文字（どちらも各言語ごと）。審査用のスクリーンショット（課金画面）と審査メモも商品ごとに要ります。

### 4-1. 全部開く（この版で申請するもの、売り物はこれ1つ）

- 製品ID：`com.benkeicreate.matope.lifetime`
- 種類：非消耗型
- 参照名（ASC内だけ）：`All Words + No Ads (lifetime)`
- 価格：未定（専門パックがそろってから決める）

| 言語 | 表示名 | 説明 |
|---|---|---|
| 英語（米国） | All Words · No Ads | Every word, including future ones. No ads. |
| 日本語 | すべての語＋広告なし | 今後増える語も含めてすべて解放。広告も消えます。 |

文字数（表示名 / 説明）：英語 18 / 42、日本語 10 / 24。上限内です。

審査メモ（商品ごと）：
> Unlocks every word in the main collection permanently, including words added in later updates, and removes the banner ad. Locked words can also be opened for free by watching optional reward videos (2 words per video, up to 5 videos a day). Tap the lock on any word from 101 onward, or Settings > All Words, to see the purchase screen. Restore Purchases is on the same screen and in Settings.

### 4-2. 作らないもの

100語パック（`com.benkeicreate.matope.vol2`）と500語パック（`com.benkeicreate.matope.words500.vol3to7`）は、2026-12-21 の売り方の変更でアプリに出なくなりました。ASC では作らなくてかまいません。

### 4-3. あとでオンにするもの（参考）

| 製品ID | 英語 表示名 / 説明 | 日本語 表示名 / 説明 |
|---|---|---|
| `com.benkeicreate.matope.plus.monthly` | MATOPE Plus Monthly / Every word while your subscription is active. | MATOPE Plus 月額 / 購読中はすべての語を見られます。 |
| `com.benkeicreate.matope.plus.yearly` | MATOPE Plus Yearly / Every word while your subscription is active. | MATOPE Plus 年額 / 購読中はすべての語を見られます。 |

サブスクをオンにするときは、App Store の説明文の最後に利用規約（Apple 標準 EULA）とプライバシーポリシーのリンクを入れるのが審査の条件です。

### 4-4. アプリ内の文言との関係

課金画面は `monetization.json` の `headline` / `detail` を優先して表示し、なければ ASC の表示名・説明を使います。アプリ内は「All Words · No Ads」「Every word in the main collection, including words added in updates. No ad bar. Pay once.」で、ASC の説明と同じ意味です。

---

## 5. 審査メモ（App Review Information › Notes）の案

> MATOPE is a viewing app for Japanese onomatopoeia (sound and mimetic words) with original artwork and pronunciation.
>
> - No account or sign-in is required.
> - Words 1–100 are free. Locked words can be opened by watching an optional reward video (2 words per video, up to 5 videos a day, only when the user taps "Watch a short video"), or all at once with the "All Words · No Ads" in-app purchase.
> - A banner ad is shown at the bottom of the viewer. It is removed for anyone who has made a purchase.
> - Ads are served by Google AdMob. Google's consent message (UMP) appears where required by law, followed by the App Tracking Transparency prompt. Ad privacy settings are in Settings > Privacy.
> - Restore Purchases is available on the purchase screen and in Settings.

---

## 6. ポリシーを載せる場所の案（まだ何もしていません）

| 案 | URLの例 | よい点 | 気をつける点 |
|---|---|---|---|
| **A. GitHub Pages のユーザーサイト（おすすめ）** | `https://ben-kei-create.github.io/matope/privacy/` | 無料。リポジトリ `Ben-Kei-create.github.io` を公開で作るだけ。サイトの直下に **app-ads.txt** も置ける（AdMob が推奨、マーケティングURLと同じドメインが条件） | 新しい公開リポジトリが1つ増える |
| B. このリポジトリ（matope）の GitHub Pages | `https://ben-kei-create.github.io/matope/privacy-policy.en` | リポジトリは公開なのでそのまま使える | `docs/` から公開すると、日本語の作業メモ（MONETIZATION.md など）も一緒に公開ページになる。app-ads.txt はドメイン直下に置けない |
| C. 持っている独自ドメインのサイト | 例 `https://（ドメイン）/matope/privacy` | 見た目を自由にできる。app-ads.txt も置ける | 本業のブログなどと同じドメインにするかは好みで |
| D. Notion の公開ページ | `https://（ワークスペース）.notion.site/...` | すぐ作れる | app-ads.txt を置けない。表示が遅いことがある |

A にする場合の流れ（本人の作業）：
1. GitHub で公開リポジトリ `Ben-Kei-create.github.io` を作る
2. `matope/privacy/index.md` に英語版、`matope/privacy/ja/index.md` に日本語版を置く（埋めた後のもの）
3. 直下に `app-ads.txt`（中身は AdMob の「app-ads.txt」画面に出る1行）
4. Settings › Pages で公開されたら、URL を `app.json` の `privacyPolicyURL`、ASC の「プライバシーポリシーURL」、AdMob の GDPR メッセージ設定に入れる
5. ASC の「マーケティングURL」を `https://ben-kei-create.github.io/` にすると、app-ads.txt の確認が通る

言っていただければ、ページ用のファイル一式（index.md と app-ads.txt の置き場所）をこちらで用意します。リポジトリ作成と公開はご本人の操作です。

---

## 7. App Store の掲載文（2026-12-25 追加）

文字数の上限：名前 30、サブタイトル 30、プロモーションテキスト 170、キーワード 100（カンマ区切り、空白なし）、説明 4,000。

### 英語（米国）＝主な言語

- **名前：** MATOPE
- **サブタイトル：** Japanese Sounds as Art（22文字）
- **プロモーションテキスト：** Feel Japanese beyond words. Tap a word to hear it, feel its vibration, and swipe up for what it means. Words 1–100 are free.（124文字）
- **キーワード：** `onomatopoeia,japanese,learn japanese,manga,anime,kana,vocabulary,words,art,sounds,language,study`（96文字）
- **説明：**

> Japanese has a word for how things sound, look and feel: キラキラ for sparkling, ふわふわ for fluffy, ドキドキ for a pounding heart. MATOPE shows each one as a work of art, with its own colors, typeface and illustration.
>
> - Tap a word to hear it read aloud, and feel its own vibration: a heartbeat for ドキドキ, soft swells for ふわふわ.
> - Swipe up for the meaning, nuance and an example sentence with romaji and English.
> - Pull down for related words, and hear pairs like キラキラ and ギラギラ side by side to learn what the small marks change.
> - Explore the Sense Map, where every word sits between soft and hard, sound and manner. It lights up as you open more words.
> - Study mode: look at a set of new words, then answer short questions, with spaced review.
> - Keep your favorites, share any word as an image, and put today's word on your Home Screen with the widget.
> - Send words as stickers in Messages.
>
> Words 1–100 are free. Open more for free by watching a short video, or unlock every word and remove ads with a single purchase.
>
> No account. Your favorites and history stay on your iPhone.

### 日本語（任意。日本のストアにも出すなら）

- **名前：** MATOPE（マトペ）
- **サブタイトル：** オノマトペを、アートで味わう
- **プロモーションテキスト：** 語をタップすると音と振動。上にスワイプで意味。最初の100語は無料。
- **キーワード：** `オノマトペ,擬音語,擬態語,日本語,英語,イラスト,単語,学習,アート,漫画`
- **説明：** 英語の説明を日本語に置きかえたもので可。アプリの画面は英語なので、説明の最初に「アプリ内の表示は英語です」と一言入れるのがおすすめ。

### スクリーンショット（必須）

- iPhone 6.9インチ（1320×2868 または 1290×2796）を3〜10枚。おすすめの順番：①キラキラの鑑賞画面 ②詳細画面（意味と例文） ③感覚マップ ④聞き比べ ⑤ギャラリー ⑥Studyモード
- iMessage拡張を入れる場合は、メッセージアプリでステッカーを開いた画面（iMessage用の枠）
- 撮るときは広告バーが出ないよう、StoreKitのテスト購入を済ませた状態で撮るときれいです

---

## 8. リリースまでの残り（2026-12-25 時点）

コード・データ・文面でこちらができることは終わっています。残りは画像と、本人の操作だけです。

### 画像（残り）

| 何 | どこに | メモ |
|---|---|---|
| App Store のスクリーンショット | ASC | 上の7章 |
| iMessage App Icon（横長、1024×768 を含む一式） | `MATOPEStickers/Assets.xcassets` | iMessage拡張を入れる場合だけ。`docs/NEW_FEATURES.md` 5章 |
| 語のイラスト | `MATOPE/Resources/Artwork/` | 今の200語はすべてそろっている。次の巻（201語目〜）の絵は `WordBank/artwork/` に作成中のものがある |

### 録り直し（音声）

- 例文を直した5文（`docs/RERECORD_EXAMPLES.txt`）。録れるまでは iPhone の音声が読みます。録ったら `MATOPE/Resources/Audio/examples/<番号>_trencherd.m4a` に置き、`MATOPETests/DataIntegrityTests.swift` の `examplesAwaitingRecording` から消す

### 次の巻（201語目〜）を入れる前に

- WordBank の語には例文のローマ字（exampleRomaji）がまだない。巻をアプリに入れる前に足す（アプリのテストが求めるため）
- WordBank で例文を直した35文は録り直しが要る（`docs/RERECORD_EXAMPLES_WORDBANK.txt`）。見直しの記録は `docs/EXAMPLE_REVIEW_2026-12.md`

### 本人の操作

1. Macで `git pull` → ビルドとテスト（⌘U）
2. ウィジェット・ステッカーのターゲット追加と App Group（`docs/NEW_FEATURES.md` 3〜5章）
3. ASC：アプリの作成、掲載文（7章）、スクリーンショット、「Appのプライバシー」（3章）、年齢区分、課金商品 `com.benkeicreate.matope.lifetime` の作成と**値段**（4章）、審査メモ（5章）
4. ASC でアプリができたら、App Store ID を `MATOPE/Resources/Data/app.json` の `appStoreID` に入れる（評価・共有ボタンが出る）
5. GiveTeX のプライバシーページ（`https://www.givetex.org/apps/matope/privacy/`）が公開されているかの確認。ここからは開けなかったため未確認。`docs/privacy-policy.*.md` にウィジェットとステッカーの一文を足したので、ページにも同じ一文を
6. app-ads.txt：ASC のマーケティングURL（`https://www.givetex.org/apps/matope/`）のドメイン直下（`https://www.givetex.org/app-ads.txt`）に AdMob の1行があるか確認
7. ステッカー規約（`docs/STICKER_TERMS.md`）の文面の確認
8. Archive → TestFlight → 審査に提出
