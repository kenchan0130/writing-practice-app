import XCTest

/// おねがいの知らせと、保護者用の確認を押して確かめる。
final class FlowParentUITests: MojimachiUITestCase {
  // MARK: - 4b. おねがいを押す → 保護者用の画面のお知らせ（D54・D160）

  @MainActor func testWishShowsInParentArea() {
    openMap()
    tap(button("カタカナ"), "カタカナの つまみ")
    tap(button("カ"), "鍵つきの カ")
    tap(button("おとなのひとに おねがいする"), "おねがいのボタン")
    XCTAssertEqual(app.staticTexts["lockTitle"].label, "おねがい できたよ")
    // しばらくすると、地図へ戻る。
    let gone = NSPredicate(format: "exists == false")
    expectation(for: gone, evaluatedWith: app.staticTexts["lockTitle"])
    waitForExpectations(timeout: 10)
    XCTAssertTrue(button("ニ").exists, "おねがいのあと地図へ戻らない")
    tap(button("もどる"), "地図の ←")
    openGate()
    answerGate()
    let notice = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'カタカナをやりたがっています'"))
      .firstMatch
    XCTAssertTrue(notice.waitForExistence(timeout: 10), "おねがいのお知らせが出ない")
    XCTAssertFalse(notice.label.contains("回"), "回数を出してはいけない")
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
    for page in ["子どもたち", "書く練習", "音と表示", "購入", "データとプライバシー", "サポート", "学習記録"] {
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
