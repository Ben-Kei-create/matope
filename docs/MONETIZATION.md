# 収益化のしくみと、オーナーがやること（MATOPE）

## アプリの中のしくみ

| 項目 | 内容 | 設定場所 |
|---|---|---|
| 無料の語 | 鑑賞順の最初の100語 | `onomatopoeia.json`（`packId` がない語は無料） |
| 毎日の無料解放 | **今はなし（0）**。数字を入れると初回起動日から1日その数ずつ開く | `monetization.json` の `freeWords.dailyUnlocks` |
| リワード動画 | 自分でボタンを押したときだけ再生。最後まで見ると2語を永久解放。1語目は今見ている鍵付きの語（ギャラリーから開いた場合はタップした語）。**1日5本まで**（1日10語）。上限に達すると「That's today's videos. More tomorrow.」と出て、次の日に戻る。全体の語数の上限はなし | `rewarded.wordsPerVideo`、`rewarded.maxVideosPerDay`（0で上限なし） |
| 無料で開く順番 | 動画で選ばれた語が先、残りはまだ鍵のかかっている語を鑑賞順の前から | — |
| 画面下の広告バー | AdMob のアダプティブバナー。語ごとの背景色になじむ帯の中に表示。**何か1つでも購入した人には出さない** | `monetization.json` の `banner`（`enabled` を `false` にすると消える。`hideForPurchasers` で購入者の扱い） |
| **全部開く（買い切り、売り物はこれ1つ）** | `com.benkeicreate.matope.lifetime`。本編の鍵付きの語をすべて開き、広告バーも消える。値段は未定（専門パックがそろってから決める）。`packIds` は本編の巻（vol2〜vol25）を1つずつ並べている。`"*"` にすると専門パックまで開いてしまうので使わない。**本編に巻を足したら、その巻のIDをここにも足す**（買った人には次の起動で自動で開く） | `products` |
| 100語パック・500語パック | 2026-12-21 に `enabled: false`（売らない）。設定は残してある | `products` |
| 専門パック（方言・漢語） | 別売りの買い切り。方言 `com.benkeicreate.matope.dialect`（163語）、漢語 `com.benkeicreate.matope.kango`（83語）。本編の「全部開く」では開かない。各パックの先頭5語は試聴用に開いている。古語は未着手 | `monetization.json` / `dialect.json` / `kango.json` |
| MATOPE Plus | **今は `subscriptionsEnabled: false`**（オフのまま） | `subscriptionsEnabled` |

起動時の順番：スタート画面 →（4語めくったとき、または鍵付きの語・課金画面・動画ボタンに触れたとき）Google の同意メッセージ（EU・英国など法律で必要な地域だけ）→ iOS のトラッキング許可（1回だけ）→ 広告SDKの開始と動画の読み込み。

広告ID：アプリID `ca-app-pub-4859622277330192~4416226764`（ビルド設定 `ADMOB_APP_ID`）、リワード広告ユニット `ca-app-pub-4859622277330192/4310762473`、バナー広告ユニット `ca-app-pub-4859622277330192/3161332338`（どちらも `monetization.json`）を設定済み。

テスト広告：Debug ビルド（Xcode から実機に入れたもの）は常に Google のテスト広告。本番の広告が出るのは Release ビルド（TestFlight・App Store）だけです。Release でもテスト広告にしたいときは `rewarded.useTestAds` と `banner.useTestAds` を `true` に。

### 注意
- **売り方（2026-12-21 本人決定）：** 最初の100語は無料、動画1本で2語（1日5本まで）、1回の買い切りで本編すべてが開いて広告も消える。買う理由を「全部開く＋広告が消える」の1つにまとめる形です。
- **数の目安：** 鍵付きは最終的に2,400語。動画だけで全部開くには1,200本、1日5本で約8か月。急ぐ人には買う理由が残ります。毎日の自動解放は、広告を見る理由が薄れるので0にしました（戻すなら `dailyUnlocks` に数字を入れる）。

## オーナーがやること

### AdMob（Google）
1. ~~アプリIDとリワード広告ユニットIDをアプリに入れる~~（済み）
2. リワード広告ユニットの報酬の数と名前は何でもよい（アプリは `monetization.json` の2語を使う。AdMob 側の表示も「2」にそろえておくと分かりやすい）。1日5本の上限はアプリ側で数えるので、AdMob の「表示頻度の上限」は設定しなくてよい
3. 「プライバシーとメッセージ」で **欧州の規制（GDPR）向けメッセージ** を作って公開する。プライバシーポリシーのURLが要る。iOS の「IDFA 説明メッセージ」も任意で作れる
4. 支払い情報（受け取り口座・税務情報）を登録する
5. App Store に公開したあと、AdMob でアプリを **ストアにリンク** する
6. 開発者のウェブサイトに **app-ads.txt** を置く（推奨。AdMob の「app-ads.txt」に中身が出る。App Store のマーケティングURLと同じドメインに置く）

IDを変えるときは：
- アプリID：Xcode → TARGETS「MATOPE」→ Build Settings で `ADMOB_APP_ID` を検索して書き換え（Debug と Release の両方）
- 広告ユニットID：`MATOPE/Resources/Data/monetization.json` の `rewarded.adUnitID`
- 本番広告に切り替え：同じファイルの `rewarded.useTestAds` を `false` に

自分の本番広告をタップすると AdMob の規約違反になるので、実機での確認は Debug ビルド（常にテスト広告）で。

### App Store Connect（Apple）
1. 「契約／税金／口座情報」で有料Appの契約、税務、口座を済ませる
2. App内課金（非消耗型）を作る。IDは下のとおり（違うIDにしたら `monetization.json` も直す）
   - `com.benkeicreate.matope.lifetime`：All Words · No Ads（値段は未定）。本編用
   - `com.benkeicreate.matope.dialect`：Dialect Pack（ローカルテスト価格 $1.99。本番価格は未定）
   - `com.benkeicreate.matope.kango`：Kango Pack（ローカルテスト価格 $0.99。本番価格は未定）
   - 100語パック・500語パックは作らなくてよい（アプリでは売らない）
3. サブスクリプションはオンにするときに：グループ「MATOPE Plus」に `com.benkeicreate.matope.plus.monthly`（$2.99/月）と `com.benkeicreate.matope.plus.yearly`（$14.99/年）。オンにする前に、App Store の説明文に利用規約（EULA）とプライバシーポリシーのリンクを入れる（審査で必須）
4. 「App のプライバシー」を AdMob に合わせて回答し直す（回答案は `docs/APP_STORE_SUBMISSION.md` の3章）。おおむね、デバイスID・製品の操作・広告データ・診断・おおよその位置情報を「サードパーティ広告」「分析」目的で収集、トラッキングに使用「あり」
5. 年齢区分の質問で、広告が入ることを反映する
6. App Store Small Business Program に申し込む（手数料15%）
7. 審査メモには、バナー広告（購入者には出さない）とリワード動画（押したときだけ）の両方を書く。文面の案は `docs/APP_STORE_SUBMISSION.md` の5章

### Xcode
1. プロジェクトを開くと Google Mobile Ads と User Messaging Platform のパッケージが自動で取得される（File → Packages → Resolve Package Versions でも可）
2. ビルドして実機で確認：鍵付きの語の「FREE · 2 WORDS」、課金画面の「Watch a short video」、トラッキング許可の表示、購入と復元（`MATOPE.storekit`）
