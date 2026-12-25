# 新機能（2026-12）：感覚マップ・語ごとの振動・聞き比べ・ウィジェット・iMessageステッカー

この5つは、すべて `main` に入っています。クラウドではXcodeでビルドできないため、**まだ一度もビルドしていません**。下の「1. まずビルド」から順に進めてください。

| 機能 | どこにあるか | 本人の作業 |
|---|---|---|
| 感覚マップ | 鑑賞画面の右上の新しいボタン（六角の点の形） | なし（ビルドして確認だけ） |
| 語ごとの振動 | 絵や文字をタップしたとき／詳細画面の手のボタン／設定「Feel each word」 | 実機で触って確認（シミュレーターは振動しない） |
| 聞き比べ | 詳細画面の「Compare · 聞き比べ」／ギャラリーの「…」→ Sound Pairs | なし |
| ウィジェット | ホーム画面・ロック画面 | Xcodeでターゲット追加とApp Group（下の3・4） |
| iMessageステッカー | メッセージアプリのアプリ一覧 | Xcodeでターゲット追加とApp Group（下の3・5）、アイコン画像 |

---

## 1. まずビルド（アプリ本体だけ）

1. Macのターミナルで手元のクローンを最新にする
   ```sh
   cd /Applications/MATOPE-repo
   git pull
   ```
   （クローンが別の場所なら、そのフォルダで `git pull`）
2. `MATOPE.xcodeproj` を開く
3. ⌘U でテストを回す。新しいテストは `MATOPETests/SenseFeaturesTests.swift`（マップの配置、振動、聞き比べの組）
4. ▶︎ Run。鑑賞画面の右上にボタンが1つ増えています（左から マップ・Study・♡・ギャラリー）

この段階では App Group がないので、ウィジェットとステッカー用のファイルは書き出されません（アプリはこれまでどおり動きます）。

ビルドが通らなかったら、エラーの全文をそのまま送ってください。

## 2. 何ができたか

### 感覚マップ（`Views/SenseMapView.swift`、`Models/SenseMap.swift`）

- 上半分が「音 ↔ 様子」、左右が「やわらか ↔ かたい」の地図。その下に「気持ち・その他」の帯（イライラ、ズキズキなど、音でも見た目でもない語と、うまく置けない語）
- 点を1回タップ → その語の名前（日本語・ローマ字・英語ひとこと）がその語のデザインのカードで出る。開いている語なら振動も鳴る
- 同じ点をもう一度タップ（またはカードをタップ） → いつもの鑑賞画面のその語へ
- 開いている語＝その語の色の点、鍵付き＝輪、まだアプリに入っていない語＝淡い点
- **マップが育つ**：動画や課金で語が開くと点が灯る。次にマップを開いたとき、新しく灯った点が咲くように出て「+3 NEW」と出る。下の「Light up more words」から課金画面へ（鍵付きの点を選んでいれば、動画はその語から開く）
- ピンチで拡大、拡大中はドラッグで移動。2倍近くまで拡大すると語の名前が点の横に出る
- 位置は `Resources/Data/sensemap.json`（2,500語ぶん）。巻を足しても位置はもうあります
- 位置を手で直したいとき：`WordBank/tools/build_sensemap.py` の `OVERRIDES` に `"00001": [x, y, "f"]`（x: 0やわらか〜1かたい、y: 0音〜1様子、"f"=上の地図／"o"=帯）を書いて
  ```sh
  python3 WordBank/tools/build_sensemap.py
  ```

### 語ごとの振動（`Services/WordHaptics.swift`）

- Core Haptics で、語ごとに違う振動。ドキドキ＝鼓動、ふわふわ＝やわらかいふくらみ2回、ゴロゴロ＝低く長いうなり、キラキラ＝細かい粒、ザーザー＝雨、ズキズキ＝重い脈など22語は手作り
- ほかの語は音から自動で作る：濁音は重く鈍く、か行・た行は硬く鋭く、ぱ行は軽くはじける、は行・ま行・な行はやわらかく、っ は急に止まり、ー は長く、ん は余韻
- 鳴る場所：絵や文字をタップしたとき（発音と同時）、詳細画面の手のボタン、マップで点を選んだとき、聞き比べでタップしたとき。例文の再生では鳴らない
- 設定の Feel に「Feel each word」（初期オン）。オフ、または Core Haptics がない機種（iPadなど）では、これまでどおりの軽い振動
- 手作りの語を増やすときは `HapticScore.signatures` に足す

### サクッと共有（追加）

- 鑑賞画面の右下に小さな共有ボタン（開いている語だけ）。1回押すと、その語の絵（正方形）と「キラキラ (kira kira): Sparkling. Found in MATOPE」＋リンクで共有シートが開く
- 長押しで、ストーリーサイズ（9:16）での共有と、写真への保存
- 詳細画面の共有ボタンも、メニューを挟まず1回で共有シートが開く形にした（長押しで同じ選択肢）

### 下に引いて関連する語（追加）

- 鑑賞画面の操作：左右＝次の語（これまでどおり）、上＝詳細、**下に引く＝その語の関連する語**
- 上から関連する語のパネルが下りてくる。聞き比べの組（キラキラ↔ギラギラ）が先、続いてデータの関連語（詳細画面の Related と同じもの）。語をタップでその語へ（鍵付きは課金画面）。上にスワイプか、外側をタップで閉じる
- 関連する語がない語は、画面の上にうっすら「No related words for ○○ yet」と出て消える
- 下向きの操作はこれまで何も割り当てがなかったので、ぶつかる操作はない。最初のヒントの文に「pull down for related」を足した

### 聞き比べ（`Models/SoundPairs.swift`、`Views/CompareViews.swift`）

- 最初の音の ゛゜ だけが違う語の組を自動で見つける（キラキラ/ギラギラ、コロコロ/ゴロゴロ、ハラハラ/バラバラ/パラパラ など）。今のアプリ内200語で18組、全2,500語なら540組
- 詳細画面の下に「Compare · 聞き比べ」。2語がそれぞれの語のデザインで並び、タップで音と振動、「Play both」で軽い方→濁った方の順に続けて再生。濁点が何を変えるかを1行で説明
- ギャラリーの「…」メニュー → Sound Pairs で全部の組を一覧
- 片方が鍵付きなら、その語は伏せて表示。タップで課金画面へ

### ウィジェット（`Extensions/MATOPEWidget/`）

- 「Today's Word」：開いている語から1日1語、その語の背景色・書体・絵で出す
- 大きさ：ホーム画面の小・中、ロック画面の長方形・1行
- アプリが次の14日分を共有フォルダに書いておくので、アプリを開かなくても0時に語が変わる
- タップでその語をアプリで開く（`matope://word/00001`）

### iMessageステッカー（`Extensions/MATOPEStickers/`）

- メッセージアプリで、語のデザインをそのままステッカーとして送れる（408×408、角は透明）
- **最初に規約の画面が出て、チェックを入れて「Agree and Continue」を押すまで送れない**。規約の文面は `docs/STICKER_TERMS.md`（アプリ内の文は `StickerTerms.points`）。文面を変えて同意し直してもらうときは `StickerTerms.version` を1つ上げる
- 入る語：♡で残した語が先（最大120語）、今日の語、♡が少ないうちは開いている語で24語まで埋める
- 画像はアプリが作って共有フォルダに置く（`SharedContentExporter`）。アプリを開いたときや♡を付けたときに更新

---

## 3. App Group（ウィジェットとステッカーの両方に必要）

アプリと拡張機能が同じフォルダを読み書きするための設定です。グループ名は **`group.com.benkeicreate.matope`**。

1. ターゲット **MATOPE** → Signing & Capabilities → 左上の「+ Capability」→ **App Groups**
2. 「+」で `group.com.benkeicreate.matope` を追加してチェック
3. 下の4・5で作るターゲットにも同じ App Group を付ける

Bundle ID を `com.benkeicreate.matope` から変えた場合は、グループ名も合わせて変え、次の2か所の文字を同じにしてください。
- `MATOPE/Services/SharedContainer.swift` の `appGroupID`
- `Extensions/Shared/SharedFormat.swift` の `appGroupID`

## 4. ウィジェットのターゲットを足す

1. File → New → Target… → **Widget Extension** → Next
2. Product Name：`MATOPEWidget`。「Include Live Activity」「Include Control」「Include Configuration App Intent」はすべて**オフ** → Finish（「Activate scheme?」は Activate でもCancelでも可）
3. Xcodeが作った `MATOPEWidget` フォルダの中の **.swift ファイルだけ**を削除（Move to Trash）。`Info.plist` と `Assets.xcassets` は残す
4. File → Add Files to "MATOPE"… → `Extensions/MATOPEWidget` フォルダを選ぶ → 「Create folders」→ Targets は **MATOPEWidget だけ**にチェック → Add
5. 同じように `Extensions/Shared` フォルダを追加。Targets は **MATOPEWidget と MATOPEStickers**（5でステッカーを作った後なら両方。先にウィジェットだけなら MATOPEWidget、あとで Shared フォルダを選んで右の File Inspector の Target Membership で MATOPEStickers にもチェック）
6. ターゲット MATOPEWidget → General → Minimum Deployments を **iOS 17.0**
7. ターゲット MATOPEWidget → Signing & Capabilities → Team を設定 → App Groups で `group.com.benkeicreate.matope` にチェック
8. アプリを一度実行（語と書体のファイルが共有フォルダに書かれる）→ ホーム画面を長押し → 「+」→ MATOPE → Today's Word

## 5. iMessageステッカーのターゲットを足す

1. File → New → Target… → **iMessage Extension** → Next
2. Product Name：`MATOPEStickers` → Finish
3. Xcodeが作った `MATOPEStickers` フォルダの中の `MessagesViewController.swift` と `MainInterface.storyboard` を削除（Move to Trash）。`Info.plist` と `Assets.xcassets` は残す
4. その `Info.plist` を開き、`NSExtension` の中を次のようにする
   - `NSExtensionMainStoryboard` の行を削除
   - `NSExtensionPrincipalClass` を追加し、値を `$(PRODUCT_MODULE_NAME).MessagesViewController`
   - `NSExtensionPointIdentifier` は `com.apple.message-payload-provider` のまま
5. File → Add Files to "MATOPE"… → `Extensions/MATOPEStickers` を選ぶ → Targets は **MATOPEStickers だけ** → Add
6. `Extensions/Shared` の Target Membership に MATOPEStickers もチェック（4の手順5）
7. ターゲット MATOPEStickers → Minimum Deployments を **iOS 17.0**、Signing & Capabilities で Team と App Groups（`group.com.benkeicreate.matope`）
8. アプリを一度実行して♡をいくつか付ける → シミュレーターのメッセージアプリで会話を開き、入力欄の横のアプリ一覧から MATOPE → 規約に同意 → ステッカーが並ぶ

### 用意が必要な画像（本人）

- **iMessage App Icon**：`MATOPEStickers/Assets.xcassets` の「iMessage App Icon」に、Xcodeが示すサイズ一式（App Store用 1024×768 を含む横長の画像）。今のアプリアイコンを横長に置き直したもので十分です
- ウィジェットのアイコンはアプリのアイコンが使われるので不要

## 6. App Store Connect（申請のとき・本人）

- 拡張機能のApp IDとApp Groupは、XcodeのAutomatic Signingで自動登録されます
- iMessage拡張を入れると、ASCのスクリーンショットに **iMessage用**の枠が出ます。メッセージアプリでステッカーを開いた画面を撮って入れてください
- プライバシーの申告は変わりません（ウィジェットもステッカーも端末の中だけで、何も送りません）
- 申請・審査提出は本人の操作です

## 7. 確認のチェックリスト

- [ ] ⌘U のテストがすべて通る
- [ ] マップ：点を1回で名前、2回でその語に飛ぶ。鍵付きの点は2回目で課金画面
- [ ] マップ：動画で語を開いてからマップを開き直すと、新しい点が咲いて「+2 NEW」
- [ ] 実機で、ドキドキが鼓動、ふわふわがやわらかく感じる。設定「Feel each word」オフで軽い振動に戻る
- [ ] 鑑賞画面の右下の共有ボタン1回で共有シートが開く（長押しでストーリー・保存）。詳細画面の共有ボタンも1回で開く
- [ ] 鑑賞画面で下に引くと、関連する語のパネルが上から下りる。関連がない語では上にうっすら一言
- [ ] キラキラの詳細画面に聞き比べ（ギラギラ）が出て、「Play both」で2語が続けて鳴る
- [ ] ウィジェットに今日の語が出て、タップでその語が開く
- [ ] ステッカー：初回は規約の画面、同意するまで送れない。同意後は♡の語がステッカーで並び、上の「Terms」で規約を読み直せる
