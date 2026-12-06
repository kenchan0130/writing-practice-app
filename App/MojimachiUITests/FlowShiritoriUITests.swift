import XCTest

/// しりとりの1ターンを押して確かめる（D35・D45・D70・D182）。
/// `-simulateWord YES` で、書く画面はお手本どおりに自動で書く。
final class FlowShiritoriUITests: MojimachiUITestCase {
  override var fakePurchases: String { "katakana" }
  override var extraLaunchArguments: [String] {
    ["-simulateWord", "YES"]
  }

  @MainActor private func wordHeader() -> XCUIElement {
    app.descendants(matching: .any)["wordHeader"].firstMatch
  }

  @MainActor func testShiritoriOneTurn() {
    tap(button("ことば"), "ホームの ことば")
    tap(revealButton("しりとり"), "まちの地図の しりとり")
    let board = app.descendants(matching: .any)["shiritoriBoard"].firstMatch
    XCTAssertTrue(board.waitForExistence(timeout: 10), "しりとりの画面が出ない")
    let characterWord = app.descendants(matching: .any)["shiritoriCharacterWord"].firstMatch
    XCTAssertTrue(characterWord.waitForExistence(timeout: 10), "主人公のことばが出ない")
    // 候補は2〜3枚。
    let cards = app.buttons.matching(identifier: "shiritoriCard")
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 10), "候補が出ない")
    XCTAssertGreaterThanOrEqual(cards.count, 2)
    XCTAssertLessThanOrEqual(cards.count, 3)
    // 鍵のかかったカードが混ざることがあるので（D45）、書けるカードを選ぶ。
    let writable = cards.matching(NSPredicate(format: "label != %@", "かぎの かかった ことば"))
    let picked = writable.firstMatch.label
    writable.firstMatch.tap()
    // 選んだことばだけを書く。書き終えたら「つぎへ」。
    XCTAssertTrue(wordHeader().waitForExistence(timeout: 10), "書く画面が出ない")
    XCTAssertEqual(wordHeader().label, picked)
    // 「←」で戻ると、選び直せる。
    tap(button("もどる"), "書く画面の ←")
    XCTAssertTrue(writable.firstMatch.waitForExistence(timeout: 10), "しりとりへ戻らない")
    writable.firstMatch.tap()
    XCTAssertTrue(wordHeader().waitForExistence(timeout: 10))
    tap(button("つぎへ"), "つぎへ")
    // しりとりの画面に戻り、書いたことばが つながっている。
    let history = app.descendants(matching: .any)["shiritoriHistory"].firstMatch
    XCTAssertTrue(history.waitForExistence(timeout: 10), "ことばのつながりが出ない")
    XCTAssertTrue(history.label.contains(picked), "書いたことばがつながらない")
    // 次の候補が出るか、まいった・おわりで「もういっかい」が出る。
    let again = app.buttons["shiritoriAgain"].firstMatch
    XCTAssertTrue(
      cards.firstMatch.waitForExistence(timeout: 10) || again.waitForExistence(timeout: 10),
      "次の番も、おわりも出ない")
    // 「←」でまちの地図へ。
    tap(button("もどる"), "しりとりの ←")
    XCTAssertTrue(button("えき").waitForExistence(timeout: 10), "まちの地図へ戻らない")
  }
}
