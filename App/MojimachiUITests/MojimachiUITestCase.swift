import XCTest

/// UI テストの共通の土台。`-uiTesting YES` で動きと待ち時間を縮めて起動する（D171）。
class MojimachiUITestCase: XCTestCase {
  var app: XCUIApplication!
  /// 起動の引数に足すもの（テストごとに変える）。
  var extraLaunchArguments: [String] { [] }
  /// 持っていることにする購入（`-fakePurchases`）。ひらがなのことばは、どれか1つ買うと全部開く（D223）ので、
  /// ことばの流れを確かめるテストは `katakana` にする。鍵を確かめるテストだけ `none`。
  var fakePurchases: String { "none" }

  @MainActor override func setUp() async throws {
    continueAfterFailure = false
    app = XCUIApplication()
    app.launchArguments =
      [
        "-inMemoryStore", "YES", "-localOnlyStore", "YES", "-penColor", "blue", "-fakePurchases",
        fakePurchases, "-skipOnboarding", "YES", "-uiTesting", "YES",
      ] + extraLaunchArguments
    app.launch()
  }

  @MainActor func tap(_ element: XCUIElement, _ name: String) {
    XCTAssertTrue(element.waitForExistence(timeout: 10), "\(name) が見つからない")
    element.tap()
  }

  /// 消えるまで待つ。消える動きの最中は、まだ画面にあるため（消えなければ false）。
  @MainActor func waitUntilGone(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
    let end = Date().addingTimeInterval(timeout)
    while element.exists, Date() < end { Thread.sleep(forTimeInterval: 0.1) }
    return !element.exists
  }

  @MainActor func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

  /// 下の方にあるボタン（まちの地図の しりとり・ずかん など）を、上へスクロールして見える所へ出す。
  @MainActor func revealButton(_ label: String) -> XCUIElement {
    let element = button(label)
    var tries = 0
    // 出てくる動きの最中は、位置が動くので、画面の中に入って、動きが止まるまで待つ。
    while tries < 10 {
      if element.exists, element.isHittable, element.frame.maxY <= app.frame.maxY {
        let before = element.frame
        Thread.sleep(forTimeInterval: 0.6)
        if element.frame == before { break }
      } else {
        app.swipeUp()
      }
      tries += 1
    }
    return element
  }

  /// 鍵のカードを「×」で閉じる（共通の重ねる表示。D220）。
  @MainActor func closeLockCard() {
    tap(app.buttons["lockClose"].firstMatch, "鍵のカードの ×")
  }

  /// まちから いえの なかへ。いえの絵は SpriteKit の中で、画面の部品として見つからないので、
  /// 上の「いえ」のタブで行く（D212・D213）。
  @MainActor func enterHouseFromTown() {
    XCTAssertTrue(
      app.descendants(matching: .any)["townScene"].firstMatch.waitForExistence(timeout: 10),
      "まちが出ない")
    tap(app.descendants(matching: .any)["tabHouse"].firstMatch, "いえの タブ")
  }

  @MainActor func openMap() {
    tap(button("もじ"), "ホームの もじ")
    XCTAssertTrue(button("あ").waitForExistence(timeout: 10), "文字の地図が出ない")
  }

  @MainActor func openGate() {
    let gear = app.descendants(matching: .any)["保護者用の画面"].firstMatch
    XCTAssertTrue(gear.waitForExistence(timeout: 10), "歯車が見つからない")
    gear.press(forDuration: 2.5)
    XCTAssertTrue(app.staticTexts["保護者の方へ"].waitForExistence(timeout: 10), "確認の画面が出ない")
  }

  /// 親の確認の問いに答えて、OK を押す。
  @MainActor func answerGate() {
    let question = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'かける'")).firstMatch
    XCTAssertTrue(question.waitForExistence(timeout: 10))
    let answer = try! XCTUnwrap(Self.product(of: question.label), question.label)
    for digit in String(answer) { app.buttons[String(digit)].tap() }
    app.buttons["OK"].tap()
  }

  /// 「七かける六の答えを …」から積を出す（九九。十〜十九も読める）。
  @MainActor static func product(of text: String) -> Int? {
    let parts = text.components(separatedBy: "かける")
    guard parts.count == 2, let left = kanji(parts[0]),
      let right = kanji(String(parts[1].prefix(while: { $0 != "の" })))
    else {
      return nil
    }
    return left * right
  }

  @MainActor static func kanji(_ text: String) -> Int? {
    let digits: [Character: Int] = [
      "一": 1, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9,
    ]
    if text.first == "十" {
      return 10 + (text.dropFirst().first.flatMap { digits[$0] } ?? 0)
    }
    return text.count == 1 ? digits[text.first!] : nil
  }
}
