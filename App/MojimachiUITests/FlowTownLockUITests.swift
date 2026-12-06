import XCTest

/// まちと、鍵つきの字・おためしの字を押して確かめる。
final class FlowTownLockUITests: MojimachiUITestCase {
  // MARK: - 3. まち

  @MainActor func testTownAndBack() {
    // 何も集めていないあいだは、コレクションの ボタンが出ない（D229）。物を置いて、起動しなおす。
    app.terminate()
    app.launchArguments += ["-seedTown", "YES"]
    app.launch()
    tap(button("コレクション"), "ホームの コレクション")
    XCTAssertTrue(
      app.descendants(matching: .any)["tabTown"].firstMatch.waitForExistence(timeout: 10),
      "まちの タブが出ない")
    tap(button("もどる"), "まちの ←")
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "ホームへ戻らない")
  }

  // MARK: - 4. 鍵つきの字とおためしの字

  @MainActor func testLockedAndTrialCells() {
    openMap()
    tap(button("カタカナ"), "カタカナの つまみ")
    tap(button("カ"), "鍵つきの カ")
    // 鍵のカード（D160・D220）。まん中に出る。価格や「かう」は出ない。
    let title = app.staticTexts["lockTitle"]
    XCTAssertTrue(title.waitForExistence(timeout: 10), "鍵の画面が出ない")
    XCTAssertEqual(title.label, "この もじは まだ ねむっているよ")
    XCTAssertTrue(button("おとなのひとへ").exists, "「おとなのひとへ」のボタンが出ない")
    XCTAssertGreaterThanOrEqual(
      button("おとなのひとへ").frame.height, 104, "ボタンが 104pt より低い")
    XCTAssertFalse(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS '¥' OR label CONTAINS '円'"))
        .firstMatch.exists, "価格が出ている")
    XCTAssertFalse(
      app.buttons.matching(NSPredicate(format: "label CONTAINS 'かう'")).firstMatch.exists)
    // 「×」で、何も記録せずに地図へ戻る。
    closeLockCard()
    XCTAssertTrue(button("ニ").waitForExistence(timeout: 10), "地図へ戻らない")
    XCTAssertFalse(title.exists)
    tap(button("ニ"), "おためしの ニ")
    XCTAssertTrue(button("かく").waitForExistence(timeout: 10), "ニのカードが出ない")
  }

  // MARK: - 5. ABC・すうじ（D180）

  @MainActor func testAbcLockedAndTrialCells() {
    openMap()
    tap(button("ABC"), "ABC の つまみ")
    tap(button("A"), "鍵つきの A")
    let title = app.staticTexts["lockTitle"]
    XCTAssertTrue(title.waitForExistence(timeout: 10), "鍵の画面が出ない")
    closeLockCard()
    XCTAssertTrue(button("L").waitForExistence(timeout: 10), "地図へ戻らない")
    // こもじは、おためしの字がないので、どれも鍵。
    tap(button("こもじ"), "こもじの つまみ")
    tap(button("a"), "鍵つきの a")
    XCTAssertTrue(title.waitForExistence(timeout: 10), "鍵の画面が出ない")
    closeLockCard()
    // すうじの 7 は、おためしの字。カードから書く画面へ入れる。
    tap(button("すうじ"), "すうじの つまみ")
    tap(button("7"), "おためしの 7")
    tap(button("かく"), "7 のカードの かく")
    XCTAssertTrue(
      app.otherElements["もじを かく ばしょ"].firstMatch.waitForExistence(timeout: 10), "書く画面が出ない")
    XCTAssertTrue(button("7").isSelected, "7 が選ばれていない")
  }

  // MARK: - 6. おためしのことばのカード（D92・D199）

  @MainActor func testTrialWordCards() {
    openMap()
    // ひらがなには、カードはない。
    XCTAssertFalse(app.buttons["trialWordCard"].exists)
    tap(button("カタカナ"), "カタカナの つまみ")
    let bus = app.buttons["trialWordCard"].firstMatch
    XCTAssertTrue(bus.waitForExistence(timeout: 10), "バスのカードが出ない")
    XCTAssertEqual(bus.label, "バス")
    bus.tap()
    let header = app.descendants(matching: .any)["wordHeader"].firstMatch
    XCTAssertTrue(header.waitForExistence(timeout: 10), "書く画面が出ない")
    XCTAssertEqual(header.label, "バス")
    // 選べることばは、バスだけ。
    XCTAssertFalse(button("ねこ").exists, "ほかのことばが選べる")
    tap(button("もどる"), "書く画面の ←")
    XCTAssertTrue(app.buttons["trialWordCard"].waitForExistence(timeout: 10), "地図へ戻らない")
    // ABC には cat のカード。
    tap(button("ABC"), "ABC の つまみ")
    // cat は こもじのページだけ。おおもじ・すうじには出さない（D92）。
    XCTAssertFalse(app.buttons["trialWordCard"].exists, "おおもじに cat が出ている")
    tap(button("すうじ"), "すうじの つまみ")
    XCTAssertFalse(app.buttons["trialWordCard"].exists, "すうじに cat が出ている")
    tap(button("こもじ"), "こもじの つまみ")
    XCTAssertEqual(app.buttons["trialWordCard"].firstMatch.label, "cat")
  }
}
