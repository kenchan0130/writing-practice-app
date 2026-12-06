import XCTest

/// もじの地図 → カード → 書く画面と、書く画面のパネルを押して確かめる。
final class FlowLetterUITests: MojimachiUITestCase {
  // MARK: - 1. もじ → 地図 → カード → かく → もどる

  @MainActor func testMapCardWriteAndBack() {
    openMap()
    tap(button("そ"), "地図の そ")
    let write = button("かく")
    XCTAssertTrue(write.waitForExistence(timeout: 10), "字のカードが出ない")
    write.tap()
    XCTAssertTrue(
      app.otherElements["もじを かく ばしょ"].firstMatch.waitForExistence(timeout: 10),
      "書く画面が出ない")
    tap(button("もどる"), "書く画面の ←")
    XCTAssertTrue(button("かく").waitForExistence(timeout: 10), "カードへ戻らない")
    tap(button("もどる"), "カードの ←")
    XCTAssertTrue(button("そ").waitForExistence(timeout: 10), "地図へ戻らない")
    tap(button("もどる"), "地図の ←")
    XCTAssertTrue(button("プレゼント").waitForExistence(timeout: 10), "ホームへ戻らない")
    XCTAssertTrue(button("ことば").exists)
  }

  // MARK: - 1b. 書く画面のパネル（D154）

  @MainActor private func openWriting(_ char: String) {
    openMap()
    tap(button(char), "地図の \(char)")
    tap(button("かく"), "カードの かく")
    XCTAssertTrue(
      app.otherElements["もじを かく ばしょ"].firstMatch.waitForExistence(timeout: 10), "書く画面が出ない")
  }

  /// 字の移り変わりは、行の表だけ（「＜」「＞」はない。D218）。いまの字は、表の中で選ばれている。
  @MainActor func testWritingPanelRowCell() {
    openWriting("そ")
    XCTAssertTrue(button("そ").waitForExistence(timeout: 10), "行の表の そ が出ない")
    XCTAssertTrue(button("そ").isSelected, "いまの字が選ばれていない")
    XCTAssertFalse(button("まえの もじ").exists, "「＜」が残っている")
    XCTAssertFalse(button("つぎの もじ").exists, "書けるまで「つぎの もじ」は出ない")
    // ①みる のあいだは、紙に効く道具はペンだけ。
    XCTAssertTrue(button("ペンの いろ").exists, "ペンのボタンが出ない")
    // 行の表の字を押すと、その字へ移る。
    tap(button("し"), "行の表の し")
    let selected = NSPredicate(format: "isSelected == true")
    expectation(for: selected, evaluatedWith: button("し"))
    waitForExpectations(timeout: 10)
    XCTAssertFalse(button("そ").isSelected)
  }

  /// 書けたあとは、自動で次の字へ進まない。「つぎの もじ」を押して進む（D218）。
  @MainActor func testNoAutoAdvanceAfterFinishing() {
    app.terminate()
    app.launchArguments += ["-screen", "letter", "-mapChar", "あ", "-simulateWriting", "YES"]
    app.launch()
    let next = button("つぎの もじ")
    XCTAssertTrue(next.waitForExistence(timeout: 15), "つぎの もじ が出ない")
    XCTAssertTrue(button("もういっかい").exists)
    // 3秒待っても、字は あ のまま。
    Thread.sleep(forTimeInterval: 3)
    XCTAssertTrue(button("あ").isSelected, "勝手に次の字へ進んだ")
    next.tap()
    let moved = NSPredicate(format: "isSelected == true")
    expectation(for: moved, evaluatedWith: button("い"))
    waitForExpectations(timeout: 10)
  }

  /// 何も書かずに「できた！」を押しても、キャラクターが やさしく言う（D231）。
  @MainActor func testDoneWithNothingWrittenSpeaksKindly() {
    app.terminate()
    app.launchArguments += ["-screen", "letter", "-mapChar", "あ", "-simulateUntil", "jibunde"]
    app.launch()
    let done = button("できた！")
    XCTAssertTrue(done.waitForExistence(timeout: 15), "できた！ が出ない")
    done.tap()
    let notice = app.staticTexts["まず ここに かいてみよう"]
    XCTAssertTrue(notice.waitForExistence(timeout: 5), "何も書いていないのに、何も言わない")
    XCTAssertTrue(done.exists, "できた！ が消えた")
  }
}
