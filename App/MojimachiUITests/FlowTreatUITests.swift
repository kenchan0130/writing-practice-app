import XCTest

/// おたのしみ ボックスとステッカー（§3.3・§3.5・D54・D190）を押して確かめる。
final class FlowTreatUITests: MojimachiUITestCase {
  @MainActor private func relaunch(_ arguments: [String]) {
    app.terminate()
    app.launchArguments += arguments
    app.launch()
  }

  @MainActor private func element(_ id: String) -> XCUIElement {
    app.descendants(matching: .any)[id].firstMatch
  }

  /// 見えない SpriteKit のまちに貼ってあるステッカーの数（アクセシビリティの値）が `count` になるまで待つ。
  @MainActor private func waitForTownStickers(_ count: Int, _ message: String) {
    let scene = element("townScene")
    let predicate = NSPredicate(format: "value == %@", "\(count)")
    let expectation = XCTNSPredicateExpectation(predicate: predicate, object: scene)
    XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 10), .completed, message)
  }

  /// 字を 5字書くと、ホームの真ん中に おたのしみ ボックスが出る。あけると ステッカーが出て、まちに貼れる（D212・D214）。
  @MainActor func testOpenBoxAndStickInTown() {
    // 字が足りないあいだは、箱は出ない。
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "ホームが出ない")
    XCTAssertFalse(element("treatBoxOpening").waitForExistence(timeout: 1), "字が足りないのに箱が出た")
    // きょうの字を 5つ書いたことにする。
    relaunch(["-seedRecords", "5"])
    XCTAssertTrue(element("treatBoxOpening").waitForExistence(timeout: 10), "箱が出ない")
    tap(element("treatBoxOpen"), "箱")
    XCTAssertTrue(element("treatSticker").waitForExistence(timeout: 10), "ステッカーが出ない")
    tap(element("treatBoxToTown"), "まちに はる")
    // まちが、ステッカーの入れ物を開いて始まる。
    XCTAssertTrue(element("stickerTrayItem-0").waitForExistence(timeout: 10), "入れ物にステッカーがない")
    waitForTownStickers(0, "まだ貼っていないのに、まちにステッカーがある")
    // 押すだけで貼れる。
    tap(element("stickerTrayItem-0"), "入れ物のステッカー")
    waitForTownStickers(1, "まちに貼れない")
    XCTAssertTrue(element("stickerTrayEmpty").waitForExistence(timeout: 10), "入れ物が空にならない")
    tap(element("stickerTrayClose"), "入れ物の できた")
    XCTAssertTrue(element("stickerButton").waitForExistence(timeout: 10), "ステッカーのボタンが出ない")
    tap(button("もどる"), "まちの ←")
    // 5字では 1つだけ。もう箱は出ない（次は 10字）。
    XCTAssertTrue(button("コレクション").waitForExistence(timeout: 10), "ホームへ戻らない")
    XCTAssertFalse(element("treatBoxOpening").waitForExistence(timeout: 1), "2つ目の箱が出た")
    // 貼ったステッカーは、まちに残っている。
    tap(button("コレクション"), "ホームの コレクション")
    waitForTownStickers(1, "貼ったステッカーが残っていない")
  }

  /// あけずに閉じても、箱は たまらず、ホームに戻るたびに また出る。あけたあとは、どこを押しても閉じる（D212・D219）。
  @MainActor func testBoxReturnsAfterClosingAndDismissesAnywhere() {
    relaunch(["-seedRecords", "5", "-seedStickers", "1"])
    let box = element("treatBoxOpening")
    XCTAssertTrue(box.waitForExistence(timeout: 10), "箱が出ない")
    // あける前は、後ろを押しても閉じない。右上の「×」で閉じる（D219）。
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
    XCTAssertTrue(element("treatBoxOpen").exists, "後ろを押したら閉じてしまった")
    // 「×」は要素の tap だと反応しないことがあるので（押せる場所は同じ）、真ん中を座標で押す。
    XCTAssertTrue(element("treatBoxDismiss").waitForExistence(timeout: 10), "箱の × が見つからない")
    element("treatBoxDismiss").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(button("コレクション").waitForExistence(timeout: 10), "閉じない")
    XCTAssertTrue(waitUntilGone(box), "閉じていない")
    // ほかの画面から戻ると、また出る。
    tap(button("コレクション"), "ホームの コレクション")
    XCTAssertTrue(element("townScene").waitForExistence(timeout: 10))
    tap(button("もどる"), "まちの ←")
    XCTAssertTrue(box.waitForExistence(timeout: 10), "戻ったのに、箱が出ない")
    tap(element("treatBoxOpen"), "箱")
    XCTAssertTrue(element("treatBoxToTown").waitForExistence(timeout: 10), "あけたあとのボタンが出ない")
    XCTAssertFalse(button("とじる").exists, "あけたあとに「とじる」が残っている")
    // どこを押しても閉じる。
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
    XCTAssertTrue(button("コレクション").waitForExistence(timeout: 10), "あけたあと、閉じない")
    XCTAssertTrue(waitUntilGone(box), "あけたあと、閉じない")
  }

  /// 入れ物から引っぱって まちに貼る。入れ物を開いているあいだに押すと、はがれる。
  @MainActor func testDragStickerToTownAndPeel() {
    relaunch(["-seedStickers", "3"])
    tap(button("コレクション"), "ホームの コレクション")
    tap(element("stickerButton"), "まちの ステッカー")
    let scene = element("townScene")
    let item = element("stickerTrayItem-0")
    XCTAssertTrue(item.waitForExistence(timeout: 10), "入れ物にステッカーがない")
    XCTAssertTrue(element("stickerTrayItem-2").exists, "3枚 並んでいない")
    let spot = scene.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.08))
    item.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
      .press(forDuration: 0.3, thenDragTo: spot)
    waitForTownStickers(1, "引っぱって貼れない")
    XCTAssertFalse(element("stickerTrayItem-2").exists, "貼ったステッカーが入れ物に残っている")
    // 貼ったところを押すと、はがれて 入れ物に もどる。
    spot.tap()
    waitForTownStickers(0, "押しても はがれない")
    XCTAssertTrue(element("stickerTrayItem-2").waitForExistence(timeout: 10), "入れ物に もどらない")
    // まちの絵の外で はなすと、貼られない（入れ物に もどる）。
    item.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
      .press(
        forDuration: 0.3,
        thenDragTo: element("stickerTrayClose").coordinate(
          withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
    waitForTownStickers(0, "まちの外で はなしたのに貼られた")
    // 入れ物を閉じたあとは、押しても はがれない。
    tap(item, "入れ物のステッカー")
    waitForTownStickers(1, "押して貼れない")
    tap(element("stickerTrayClose"), "入れ物の できた")
    XCTAssertTrue(element("stickerButton").waitForExistence(timeout: 10), "下の列が もどらない")
  }

  /// ずかんの表紙に貼る。入れ物を開いているあいだに押すと、はがれる。
  @MainActor func testStickerOnZukanCover() {
    relaunch(["-seedStickers", "2"])
    tap(button("ことば"), "ホームの ことば")
    tap(revealButton("ずかん"), "まちの地図の ずかん")
    XCTAssertTrue(app.staticTexts["ずかん"].waitForExistence(timeout: 10), "ずかんが出ない")
    tap(element("stickerButton"), "表紙の ステッカー")
    // 新しい順に並ぶ（ハート、ほし）。
    tap(element("stickerTrayItem-0"), "入れ物のステッカー")
    XCTAssertTrue(element("coverSticker-heart").waitForExistence(timeout: 10), "表紙に貼れない")
    tap(element("coverSticker-heart"), "表紙のステッカー")
    XCTAssertFalse(element("coverSticker-heart").waitForExistence(timeout: 1), "はがれない")
    XCTAssertTrue(element("stickerTrayItem-1").waitForExistence(timeout: 10), "入れ物に もどらない")
    tap(element("stickerTrayClose"), "入れ物の できた")
    XCTAssertTrue(element("stickerButton").waitForExistence(timeout: 10), "ステッカーのボタンが もどらない")
  }

  /// 夜のまち（星・月・あかりのついた窓・眠そうな主人公）が、止まらずに開く（§3.4）。転がる物を押しても止まらない。
  @MainActor func testNightTownOpens() {
    relaunch(["-townHour", "21", "-seedTown", "YES"])
    tap(button("コレクション"), "ホームの コレクション")
    let scene = element("townScene")
    XCTAssertTrue(scene.waitForExistence(timeout: 10), "夜のまちが出ない")
    // 景色のあたりを 何か所か押す（転がる物があれば転がる。D133）。
    for dx in [0.2, 0.4, 0.6, 0.8] {
      scene.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: 0.62)).tap()
    }
    XCTAssertTrue(element("tabTown").exists, "まちが止まった")
    tap(button("もどる"), "まちの ←")
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "ホームへ戻らない")
  }

  /// いえの なかにも、ステッカーを貼れる。はがすのも同じ（D213）。
  @MainActor func testStickerInHouse() {
    relaunch(["-seedStickers", "2"])
    tap(button("コレクション"), "ホームの コレクション")
    tap(element("tabHouse"), "いえの タブ")
    let house = element("houseScene")
    XCTAssertTrue(house.waitForExistence(timeout: 10), "いえが出ない")
    tap(element("houseStickerButton"), "いえの ステッカー")
    let item = element("stickerTrayItem-0")
    XCTAssertTrue(item.waitForExistence(timeout: 10), "入れ物にステッカーがない")
    let spot = house.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
    item.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
      .press(forDuration: 0.3, thenDragTo: spot)
    let one = NSPredicate(format: "value == %@", "1")
    XCTAssertEqual(
      XCTWaiter().wait(
        for: [XCTNSPredicateExpectation(predicate: one, object: house)], timeout: 10),
      .completed, "いえに貼れない")
    // まちへ行って戻っても、残っている。
    tap(element("tabTown"), "まちの タブ")
    XCTAssertTrue(element("townScene").waitForExistence(timeout: 10))
    waitForTownStickers(0, "いえの ステッカーが まちに出た")
    tap(element("tabHouse"), "いえの タブ")
    XCTAssertEqual(
      XCTWaiter().wait(
        for: [XCTNSPredicateExpectation(predicate: one, object: house)], timeout: 10),
      .completed, "いえの ステッカーが残っていない")
  }
}
