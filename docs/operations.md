# 運用の手順

設計の方針は `docs/design.md`（§6.5、§7.3）。ここには実際の手順を書く。手順を変えたら、ここを直す。

## 開発

- main からブランチを切り、下書き（draft）のプルリクエストで進める。
- プルリクエストを出す前に、手元で `make lint` と `make test` を通す。
- 下書きを外すと、GitHub Actions の CI（`.github/workflows/ci.yml`）が動く。

## リリース

1. main に入ると、tagpr がリリースのプルリクエスト（版と CHANGELOG の更新）を作る。
2. リリースのプルリクエストをマージすると、tagpr がタグ（`v1.2.3` の形）を打つ。リポジトリにバージョンを書いたファイルはない（`.tagpr` の `versionFile = -`）。
3. Xcode Cloud は、タグを開始条件にしてビルドし、TestFlight に出す。ビルドの前に `App/ci_scripts/ci_pre_xcodebuild.sh` がタグからバージョン（1.2.3）を作り、ビルド番号は Xcode Cloud が付ける（D142）。ワークフローの作り方は下の「Xcode Cloud のワークフロー」。
4. TestFlight の内部テスト → 外部テスト → 審査 → 手動で公開。

## Xcode Cloud のワークフロー

リポジトリの側の準備は済んでいる。

- `App/ci_scripts/ci_post_clone.sh`: マクロの信頼の確認を飛ばす。
- `App/ci_scripts/ci_pre_xcodebuild.sh`: タグから版を作る。
- スキーム `Mojimachi` は共有してある。
- 署名は自動（チーム B3578L787T）。

ワークフローは、Apple のアカウントと GitHub の許可が要るので、人が一度だけ作る。

### はじめて作るとき（Xcode で）

1. Xcode で `App/Mojimachi.xcodeproj` を開く。
2. メニューの「Integrate」→「Create Workflow…」を選び、製品 Mojimachi を選ぶ。
3. 「Grant Access」で、Xcode Cloud が GitHub の `kenchan0130/writing-practice-app` を読めるようにする（GitHub の画面で許可する）。
4. ワークフローを下の「Release」の内容で作る。できたら、App Store Connect の「Xcode Cloud」の画面からも直せる。

### ワークフロー「Release」（タグで TestFlight へ）

| 項目 | 値 |
|---|---|
| 名前 | Release |
| 環境 | Xcode の最新リリース版、macOS の最新リリース版。「Clean」はオン |
| 開始の条件 | 「Tag Changes」。タグは `v` で始まるもの（Custom Tags: `v*`）。自動で取り消す（Auto-cancel Builds）はオフ |
| 動き（Actions） | 「Archive」。プラットフォーム iOS、スキーム Mojimachi、Deployment Preparation は「TestFlight and App Store」 |
| 後の動き（Post-Actions） | 「TestFlight Internal Testing」。内部テストのグループを選ぶ |
| 通知 | 失敗したときにメール |

- テストは Xcode Cloud では動かさない（D129・D130。手元の `make test` と `make app-test`、GitHub Actions で確かめる）。
- 同じコードを作り直すとき（D143）は、App Store Connect か Xcode で「Release」を手動で始め、同じタグを選ぶ。ビルド番号だけが増える。
- タグのない手動のビルドは、`App/Config/Version.xcconfig` の版のままになる。TestFlight に出すビルドは、必ずタグから作る。

### はじめてのビルドで確かめること

- `ci_post_clone.sh` と `ci_pre_xcodebuild.sh` が動いたことをログで見る（「バージョンを 1.2.3 にした」が出る）。
- TestFlight に、タグと同じ版で届く。
- 使用時間を毎月見る（D129）。

## バージョンの決まり（D142・D143）

| 場面 | やること | 例 |
|---|---|---|
| 中身（コード・データ）を直した（微修正・審査で戻されたあとの修正も含む） | パッチバージョンを上げる（tagpr の次のリリース） | 1.0.0 (1) → 1.0.1 (2) |
| 機能を足した | マイナーバージョンを上げる（tagpr のラベルで指定） | 1.1.0 |
| 同じコードを作り直すだけ（署名やアップロードの失敗など） | Xcode Cloud でビルドだけやり直す | 1.0.0 (1) → 1.0.0 (2) |

- 同じバージョンのビルドはすべて中身が同じなので、GitHub のタグ（`v1.0.0`）だけで中身が分かる。ビルド番号のタグは作らない（D143）。

## iCloud

- コンテナ: `iCloud.io.github.kenchan0130.mojimachi`（App ID `io.github.kenchan0130.mojimachi`。権利は `App/Mojimachi/Mojimachi.entitlements`）。
- いまは自分の非公開データベースだけ使う。家族の共有（共有データベース）は作らない（D148）。
- **リリースの前に、人が CloudKit Console で、開発環境のデータの形を本番に反映する（Deploy Schema to Production）。** 本番のデータの形は項目の追加だけ（D63）。アプリを署名ありで一度動かして開発環境に形ができたあと（開発ビルドでは `initializeCloudKitSchema` を使うか、記録を1行書けば形ができる）、Console の「Deploy Schema Changes」を押す。AI はできない。
- **本番のデータの形に入っていること（リリース前の確認。`docs/release/release-checklist.md`）**: `StickerRow`・`ToyBoxMoveRow`・`WishRow`（D190・D185・D160。`WishRow` は D228 で使わなくなったが、残す）と、`ProfileRow` の子ごとの設定の項目（D227）。
- **データの形に足した物（本番へ反映するまで、その版を出さない）**: `StickerRow`（ステッカー。D190）。項目は `action`・`itemID`・`sticker`・`surface`・`x`・`y` と、どの行にもある `id`・`date`・`dataVersion`・`profileID`。開発環境に形を作るには、署名ありのビルドで おたのしみ ボックスを1回あける（ステッカーの行が1行できる）。
- 同期するかは、サインインの有無ではなく、保存先がファイルかどうかで決める（アカウントがなければ標準のしくみが待つ）。保護者用の画面の状態は `CKContainer.accountStatus()` で出す。テストと `-localOnlyStore YES` の起動では iCloud に触れない。署名なしのビルドは iCloud の権利がなく、CloudKit が落ちるため、Info.plist の `MojimachiCloudKitEnabled`（`App/Config/Info-extra.plist` で `CODE_SIGNING_ALLOWED` から作る）が YES のときだけ同期する。署名なしでも、落ちるのを避けるため同期せず端末の中だけに保存する（`RecordStore.hasCloudEntitlement`）。
- 署名なしのビルド（`CODE_SIGNING_ALLOWED=NO`）とシミュレーターのテストでは同期しない。同期の確認（人が行う）は、iCloud にサインインした iPad 1台と署名ありのビルドで行う。記録を書き、書き出し（保護者用の画面の「最後に iCloud に保存した時間」が更新される）を待ち、アプリを削除して入れ直し、記録が戻ること（取り込み）を確かめる。2台での確認は、同時に書いたときや行の ID での二重防止を見たいときだけでよい（任意）。
- 「iCloud のデータを消す」の確認（人が行う。署名ありのビルドと、iCloud にサインインした iPad が要る）: 記録を書いて書き出しを待つ。保護者用の画面の「学習記録の管理」で赤いボタンを3秒長押しする（iPad のパスコードも求める設定ならそれも）。スイッチがオフに変わり、「消しました」と出ることを確かめる。CloudKit Console の開発環境（非公開データベース）で、ゾーン `com.apple.coredata.cloudkit.zone` が消えていることを見る。この iPad の記録が残り、アプリを開き直しても上げ直されない（ゾーンが戻らない）ことも見る。2台目があれば、つぎの起動で保護者用の画面に「ほかの iPad が消した」と出て同期がオフになるかを見る（標準のしくみが先にゾーンを作り直す場合は出ないので、結果を `docs/screens.md` に書く）。署名なしのビルドとテストでは、このボタンは出ない。
- 2台目の最初の起動（D63）: 1台目で記録を書いて同期したあと、2台目に入れて開く。「じゅんびちゅう…」の画面が最長10秒出て、そのあと1台目の子と記録が出ることを確かめる（子が二重にならないこと）。画面だけ見たいときは、デバッグビルドで `-forceFirstImportWait YES`（同期なしでも10秒待ちの画面を出す）。

## 公開ページ

- プライバシーポリシー: 共通のページ `https://kenchan0130.github.io/apps/privacy` の、もじまちの節（日本語 `#もじまち`、英語 `#mojimachi`）。旧 URL `https://kenchan0130.github.io/apps/mojimachi/privacy`（と `/privacy/en`）は、その節へ移る。アプリのリンクは旧 URL のまま（D73・D198）。変えるときは、`docs/release/privacy-policy.*.md` とブログのページの両方を直す
- サポート: `https://kenchan0130.github.io/apps/mojimachi`（D198）。お問い合わせは既存アプリと同じ Google フォーム（D124）

## 公開後（D119）

- お問い合わせ: 3日以内に返事。
- レビュー: 週1回まとめて全部に返事。
- クラッシュ: Sentry と Xcode のクラッシュ報告を週1回。
- ライブラリ: Dependabot の提案を確かめて入れる（原則最新の版。D147）。

## ライセンスの表示（D196）

- iOS の「設定」アプリの もじまち のページに出す。置き場は `App/Mojimachi/Settings.bundle`（作ったものをコミットする。手で直さない）。
- 作り直す: `python3 -I Scripts/make_settings_licenses.py [SwiftPM の checkouts のフォルダ]`。ライブラリの LICENSE は、checkouts にあればそこから、なければ `gh api` で `Package.resolved` の版から取る。
- 動かすとき: ライブラリを足す・版を上げた、声・効果音・書体・文字のデータの出どころ（`Resources` の NOTICE・OFL、`Content/Packs/hira/LICENSE`）を直した、とき。
- 載せないもの: swift-syntax（ビルド時のマクロだけ。アプリに入らない）、KanjiVG（確認に使っただけ）。
- 確かめる: シミュレータで「設定」→ もじまち → ライセンス。

## 元データの置き場（D112・D132・D139）

- リポジトリが公開のあいだは、圧縮前の元データと AI で作ったときの記録を、手元と外付けのディスク（または iCloud Drive）だけに置く（`Originals/` は git に入れない）。
- 非公開にしたら、GitHub のリリースにも置く。
