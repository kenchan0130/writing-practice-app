import XCTest

/// 鍵のカードから保護者用の確認へ進む流れと、保護者用の確認を押して確かめる。
final class FlowParentUITests: MojimachiUITestCase {
  // MARK: - 4b. 「おとなのひとへ」→ 確認 → 購入（D228）

  @MainActor private func openKatakanaLock() {
    openMap()
    tap(button("カタカナ"), "カタカナの つまみ")
    tap(button("カ"), "鍵つきの カ")
    XCTAssertTrue(app.staticTexts["lockTitle"].waitForExistence(timeout: 10), "鍵のカードが出ない")
  }

  /// 戻る（キャンセル）と、何も出さずに地図へ戻る。
  @MainActor func testLockAdultCancelReturnsSilently() {
    openKatakanaLock()
    tap(button("おとなのひとへ"), "おとなのひとへ")
    XCTAssertTrue(app.staticTexts["保護者の方へ"].waitForExistence(timeout: 10), "確認が出ない")
    XCTAssertTrue(waitUntilGone(app.staticTexts["lockTitle"]), "カードが閉じない")
    app.buttons["キャンセル"].tap()
    XCTAssertTrue(waitUntilGone(app.staticTexts["保護者の方へ"]), "確認が閉じない")
    XCTAssertTrue(button("ニ").waitForExistence(timeout: 10), "地図へ戻らない")
    XCTAssertFalse(app.staticTexts["lockTitle"].exists, "カードが残っている")
    XCTAssertFalse(app.navigationBars["保護者用の画面"].exists)
  }

  /// まちがえても、エラーは子どもの画面に出ない。確認の中で「もう一度」と出るだけ。閉じれば何もなかったように戻る。
  @MainActor func testLockAdultWrongAnswerStaysInGate() {
    openKatakanaLock()
    tap(button("おとなのひとへ"), "おとなのひとへ")
    XCTAssertTrue(app.staticTexts["保護者の方へ"].waitForExistence(timeout: 10))
    app.buttons["1"].tap()
    app.buttons["OK"].tap()
    XCTAssertTrue(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'もう一度どうぞ'")).firstMatch
        .waitForExistence(timeout: 10), "まちがいの知らせが出ない")
    XCTAssertFalse(app.navigationBars["保護者用の画面"].exists)
    app.buttons["キャンセル"].tap()
    XCTAssertTrue(button("ニ").waitForExistence(timeout: 10), "地図へ戻らない")
  }

  /// 通ると、購入が開き、お子さまが開こうとしたものと、その商品が目立つ。閉じると地図へ戻る。
  @MainActor func testLockAdultPassOpensPurchaseWithHighlight() {
    openKatakanaLock()
    tap(button("おとなのひとへ"), "おとなのひとへ")
    answerGate()
    XCTAssertTrue(app.navigationBars["購入"].waitForExistence(timeout: 10), "購入が開かない")
    let intent = app.staticTexts["purchaseIntent"].firstMatch
    XCTAssertTrue(intent.waitForExistence(timeout: 10), "開こうとしたものが出ない")
    XCTAssertEqual(intent.label, "お子さまがカタカナを開こうとしました")
    let highlight = app.descendants(matching: .any)["purchaseHighlight"].firstMatch
    XCTAssertTrue(highlight.waitForExistence(timeout: 10), "商品が目立たない")
    XCTAssertTrue(highlight.label.contains("カタカナ"), highlight.label)
    app.buttons["閉じる"].firstMatch.tap()
    XCTAssertTrue(button("ニ").waitForExistence(timeout: 10), "閉じたあと地図へ戻らない")
    XCTAssertFalse(app.staticTexts["lockTitle"].exists)
  }

  /// アルファベットと数字の鍵は、その商品を目立たせる。
  @MainActor func testLockAdultHighlightsAbc() {
    openMap()
    tap(button("ABC"), "ABC の つまみ")
    tap(button("A"), "鍵つきの A")
    tap(button("おとなのひとへ"), "おとなのひとへ")
    answerGate()
    let intent = app.staticTexts["purchaseIntent"].firstMatch
    XCTAssertTrue(intent.waitForExistence(timeout: 10), "開こうとしたものが出ない")
    XCTAssertEqual(intent.label, "お子さまがアルファベットと数字を開こうとしました")
    let highlight = app.descendants(matching: .any)["purchaseHighlight"].firstMatch
    XCTAssertTrue(highlight.waitForExistence(timeout: 10), "商品が目立たない")
    XCTAssertTrue(highlight.label.contains("アルファベットと数字"), highlight.label)
  }

  /// 前の確認がまだ有効でも、鍵のカードからは、必ずもう一度聞く。
  @MainActor func testLockAdultAlwaysAsksEvenIfGateIsValid() {
    openGate()
    answerGate()
    XCTAssertTrue(app.navigationBars["保護者用の画面"].waitForExistence(timeout: 10))
    app.buttons["閉じる"].firstMatch.tap()
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10))
    openMap()
    tap(button("カタカナ"), "カタカナの つまみ")
    tap(button("カ"), "鍵つきの カ")
    tap(button("おとなのひとへ"), "おとなのひとへ")
    XCTAssertTrue(
      app.staticTexts["保護者の方へ"].waitForExistence(timeout: 10), "有効な確認があっても、また聞かなければならない")
  }

  // MARK: - 5. 保護者用の確認

  @MainActor func testParentGateCancel() {
    openGate()
    app.buttons["キャンセル"].tap()
    let gone = NSPredicate(format: "exists == false")
    expectation(for: gone, evaluatedWith: app.staticTexts["保護者の方へ"])
    waitForExpectations(timeout: 10)
    XCTAssertTrue(button("もじ").exists)
  }

  @MainActor func testParentGateAnswer() {
    openGate()
    answerGate()
    XCTAssertTrue(
      app.navigationBars["保護者用の画面"].waitForExistence(timeout: 10), "保護者用の画面が開かない")
    // 開いたときは「学習記録」が選ばれていて、右に中身が出る（D217）。
    XCTAssertTrue(app.navigationBars["学習記録"].waitForExistence(timeout: 10), "学習記録が最初に出ない")
    // 確認と同じシートの中で入れ替わる。右上の「閉じる」で閉じて、ホームへ戻る。
    XCTAssertFalse(app.staticTexts["保護者の方へ"].exists, "確認が残っている")
    app.buttons["閉じる"].firstMatch.tap()
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "閉じたあとホームへ戻らない")
  }

  /// 消えるのは1字ずつ。まちがえると答えが空になって、もう一度答えられる。
  @MainActor func testParentGateDeleteAndWrongAnswer() {
    openGate()
    app.buttons["1"].tap()
    app.buttons["2"].tap()
    app.buttons["消す"].tap()
    XCTAssertEqual(app.otherElements["gateAnswer"].firstMatch.label, "1")
    app.buttons["消す"].tap()
    // 答えをわざとまちがえる（かけ算の答えは 36 以上なので、1 はまちがい）。
    app.buttons["1"].tap()
    app.buttons["OK"].tap()
    XCTAssertTrue(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'もう一度どうぞ'")).firstMatch
        .waitForExistence(timeout: 10), "まちがいの知らせが出ない")
    XCTAssertTrue(app.staticTexts["保護者の方へ"].exists, "まちがいなのに確認が閉じた")
    answerGate()
    XCTAssertTrue(
      app.navigationBars["保護者用の画面"].waitForExistence(timeout: 10), "保護者用の画面が開かない")
  }

  /// 保護者用の画面の項目を1つずつ開く。
  @MainActor func testParentAreaPages() {
    openGate()
    answerGate()
    XCTAssertTrue(app.navigationBars["保護者用の画面"].waitForExistence(timeout: 10))
    for page in ["子どもたち", "書く練習", "表示", "この iPad の音", "購入", "データとプライバシー", "サポート", "学習記録"] {
      tap(app.buttons[page].firstMatch, page)
      XCTAssertTrue(
        app.navigationBars[page].waitForExistence(timeout: 10), "\(page) が開かない")
    }
  }

  /// 赤い字の行は、確認ダイアログを出してから実行する（D217）。
  @MainActor func testResetAllAsksForConfirmation() {
    openGate()
    answerGate()
    tap(app.buttons["データとプライバシー"].firstMatch, "データとプライバシー")
    // 横向きなど狭いときは、下まで送る。
    let reset = app.buttons["全員の記録をリセット"].firstMatch
    for _ in 0..<5 where !reset.exists {
      app.collectionViews.allElementsBoundByIndex.last?.swipeUp()
    }
    tap(reset, "全員の記録をリセット")
    XCTAssertTrue(
      app.staticTexts["全員の学習記録を消しますか？"].waitForExistence(timeout: 10), "確認ダイアログが出ない")
    XCTAssertFalse(app.staticTexts["全員の記録をリセットしました。設定とまちは残っています。"].exists)
  }
}

/// 保護者用の画面は、操作がなければ閉じる（D49）。有効な時間は `-parentValiditySeconds` で縮める。
final class ParentAreaTimeoutUITests: MojimachiUITestCase {
  override var extraLaunchArguments: [String] { ["-parentValiditySeconds", "10"] }

  @MainActor func testParentAreaClosesAfterInactivity() {
    openGate()
    answerGate()
    let bar = app.navigationBars["保護者用の画面"]
    XCTAssertTrue(bar.waitForExistence(timeout: 10), "保護者用の画面が開かない")
    // 何もしないと、閉じてホームへ戻る。
    let gone = NSPredicate(format: "exists == false")
    expectation(for: gone, evaluatedWith: bar)
    waitForExpectations(timeout: 30)
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "閉じたあとホームへ戻らない")
    // 開き直すには、また確認が要る。
    openGate()
  }

  @MainActor func testTouchingKeepsParentAreaOpen() {
    openGate()
    answerGate()
    let bar = app.navigationBars["保護者用の画面"]
    XCTAssertTrue(bar.waitForExistence(timeout: 10), "保護者用の画面が開かない")
    // 有効な時間（10秒）より長く、2秒おきに触れ続ける。並列で遅くなっても間が10秒を超えないよう、間を短くとる。
    let start = Date()
    while Date().timeIntervalSince(start) < 16 {
      Thread.sleep(forTimeInterval: 2)
      app.swipeUp(velocity: .fast)
    }
    XCTAssertTrue(bar.exists, "操作しているのに閉じた")
  }
}

/// 子が2人いるとき、保護者用の画面で見る子を選べる（D227）。使っている子は変わらない。
final class ParentChildMenuUITests: MojimachiUITestCase {
  override var extraLaunchArguments: [String] { ["-seedChildren", "YES"] }

  @MainActor func testViewingAnotherChildKeepsThePlayingChild() {
    openGate()
    answerGate()
    XCTAssertTrue(app.navigationBars["保護者用の画面"].waitForExistence(timeout: 10))
    // 最初は使っている子（ゆうとくん）を見ている。
    let menu = app.buttons["viewChildMenu"].firstMatch
    XCTAssertTrue(menu.waitForExistence(timeout: 10), "子を選ぶメニューが出ない")
    XCTAssertTrue(menu.label.contains("ゆうとくん"), menu.label)
    tap(app.buttons["書く練習"].firstMatch, "書く練習")
    XCTAssertTrue(app.staticTexts["ゆうとくんの設定"].waitForExistence(timeout: 10), "設定の題が出ない")
    // 「はな」に切り替える。設定は、はなちゃんのもの（きっちり）。
    menu.tap()
    tap(app.buttons["はなちゃん"].firstMatch, "はなちゃん")
    XCTAssertTrue(app.staticTexts["はなちゃんの設定"].waitForExistence(timeout: 10), "設定の題が変わらない")
    XCTAssertTrue(app.buttons["viewChildMenu"].firstMatch.label.contains("はなちゃん"))
    // 閉じると、使っている子は ゆうとくん のまま（子どもの画面にはゆうとくんの名前）。
    app.buttons["閉じる"].firstMatch.tap()
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10))
    XCTAssertTrue(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'ゆうと'")).firstMatch
        .exists || app.buttons.matching(NSPredicate(format: "label CONTAINS 'ゆうと'")).firstMatch
        .exists, "使っている子が変わっている")
  }
}
