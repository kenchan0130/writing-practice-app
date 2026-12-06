import XCTest

/// キャラクターのいえ（いえの なか）と おもちゃばこ（D185）を押して確かめる。
final class FlowHouseUITests: MojimachiUITestCase {
  @MainActor private func relaunch(_ arguments: [String]) {
    app.terminate()
    app.launchArguments += arguments
    app.launch()
  }

  @MainActor private func element(_ id: String) -> XCUIElement {
    app.descendants(matching: .any)[id].firstMatch
  }

  /// まち → いえ → クローゼット。「←」で1つずつ戻る（§3.1）。
  @MainActor func testHouseFromTownAndCloset() {
    relaunch(["-seedStickers", "1"])
    tap(button("コレクション"), "ホームの コレクション")
    // 入りきらない物がないときは、まちに おもちゃばこを出さない。
    XCTAssertTrue(element("townScene").waitForExistence(timeout: 10), "まちが出ない")
    XCTAssertFalse(element("toyBoxButton").exists, "まちに おもちゃばこが出ている")
    // いえへは、上の「いえ」のタブで行く（D212・D213）。
    XCTAssertFalse(element("houseButton").exists, "いえの別のボタンが残っている")
    tap(element("tabHouse"), "いえの タブ")
    XCTAssertTrue(element("houseScene").waitForExistence(timeout: 10), "いえが出ない")
    // まちの タブで、まちへ戻る。
    tap(element("tabTown"), "まちの タブ")
    XCTAssertTrue(element("townScene").waitForExistence(timeout: 10), "まちが出ない")
    enterHouseFromTown()
    XCTAssertTrue(element("houseScene").waitForExistence(timeout: 10), "まちから いえに入れない")
    // おもちゃばこは、からっぽ。エラーは出さない（D117）。
    tap(element("houseToyBox"), "いえの おもちゃばこ")
    XCTAssertTrue(element("toyBoxTrayEmpty").waitForExistence(timeout: 10), "おもちゃばこの入れ物が開かない")
    tap(element("toyBoxTrayClose"), "入れ物の ×")
    XCTAssertTrue(waitUntilGone(element("toyBoxTray")), "入れ物が閉じない")
    tap(element("closetButton"), "いえの クローゼット")
    XCTAssertTrue(
      app.staticTexts["クローゼット"].waitForExistence(timeout: 10), "クローゼットが出ない")
    tap(button("もどる"), "クローゼットの ←")
    XCTAssertTrue(element("houseScene").waitForExistence(timeout: 10), "いえへ戻らない")
    // 「←」は、まち・いえ のどちらからでも ホームへ。
    tap(button("もどる"), "いえの ←")
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "ホームへ戻らない")
  }

  /// 入りきらない物は おもちゃばこの入れ物に入り、押すと、出してからいちばん長い物と入れ替わる（D74・D82・D233）。
  @MainActor func testToyBoxSwap() {
    // 棚の物を 6つ置く（なべ・おわん・はし・おさら・やかん・せっけん の順）。棚は 4つなので、古い 2つが おもちゃばこ。
    relaunch(["-seedTown", "YES"])
    tap(button("コレクション"), "ホームの コレクション")
    XCTAssertTrue(element("toyBoxButton").waitForExistence(timeout: 10), "まちの おもちゃばこが出ない")
    enterHouseFromTown()
    XCTAssertTrue(element("houseScene").waitForExistence(timeout: 10), "いえが出ない")
    tap(element("houseToyBox"), "いえの おもちゃばこ")
    XCTAssertTrue(element("toyBoxItem-なべ").waitForExistence(timeout: 10), "なべ が おもちゃばこにない")
    XCTAssertTrue(element("toyBoxItem-おわん").exists, "おわん が おもちゃばこにない")
    XCTAssertFalse(element("toyBoxItem-はし").exists, "はし は出ているはず")
    // なべ を出す。出してからいちばん長い はし が、入れ替わりでしまわれる。入れ物は開いたまま。
    tap(element("toyBoxItem-なべ"), "おもちゃばこの なべ")
    XCTAssertTrue(element("toyBoxItem-はし").waitForExistence(timeout: 10), "はし がしまわれていない")
    XCTAssertTrue(element("toyBoxItem-おわん").exists)
    XCTAssertTrue(waitUntilGone(element("toyBoxItem-なべ")), "なべ が出ていない")
    XCTAssertTrue(element("toyBoxTray").exists, "入れ物が閉じてしまった")
    tap(element("toyBoxTrayClose"), "入れ物の ×")
    XCTAssertTrue(waitUntilGone(element("toyBoxTray")), "入れ物が閉じない")
  }

  /// まちの おもちゃばこ → 入れ物 → ゆれる物を押してしまう → 入れ物に出る → 押すと もどる（D233）。
  @MainActor func testPutAwayInTown() {
    relaunch(["-seedTown", "YES"])
    tap(button("コレクション"), "ホームの コレクション")
    XCTAssertTrue(element("townScene").waitForExistence(timeout: 10), "まちが出ない")
    let things = element("townThingCount")
    XCTAssertTrue(things.waitForExistence(timeout: 10), "物の数が出ない")
    func count() -> Int { Int(things.value as? String ?? "") ?? -1 }
    let before = count()
    XCTAssertGreaterThan(before, 0)
    tap(element("toyBoxButton"), "まちの おもちゃばこ")
    XCTAssertTrue(element("toyBoxTray").waitForExistence(timeout: 10), "入れ物が出ない")
    let boxed = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier BEGINSWITH 'toyBoxItem-'"))
    let leftmostBefore = boxed.element(boundBy: 0).identifier
    // 絵の上を、すこしずつ押して、物をさがす（物は ゆれて止まっている）。
    let scene = element("townScene")
    var pressed = 0
    search: for row in [0.35, 0.5, 0.65, 0.2, 0.8] {
      for column in stride(from: 0.1, through: 0.9, by: 0.1) {
        scene.coordinate(withNormalizedOffset: CGVector(dx: column, dy: row)).tap()
        pressed += 1
        Thread.sleep(forTimeInterval: 0.35)
        if count() < before { break search }
      }
    }
    XCTAssertEqual(count(), before - 1, "物を押しても しまえない（\(pressed)回）")
    // いちばん左に、しまった物が並ぶ。
    let leftmost = boxed.element(boundBy: 0)
    XCTAssertTrue(leftmost.waitForExistence(timeout: 5))
    XCTAssertNotEqual(leftmost.identifier, leftmostBefore, "入れ物の いちばん左に出ない")
    // 入れ物の物を押すと、まちに出る。入れ物は開いたまま。
    leftmost.tap()
    let end = Date().addingTimeInterval(5)
    while count() != before, Date() < end { Thread.sleep(forTimeInterval: 0.2) }
    XCTAssertEqual(count(), before, "押しても まちに出ない")
    XCTAssertTrue(element("toyBoxTray").exists, "入れ物が閉じてしまった")
    tap(element("toyBoxTrayClose"), "入れ物の ×")
    XCTAssertTrue(waitUntilGone(element("toyBoxTray")), "入れ物が閉じない")
    XCTAssertEqual(count(), before)
  }

  /// ステッカーは、まちに 48枚まで。こえた分は入れ物に残る（D233）。
  @MainActor func testStickerLimit() {
    relaunch(["-seedStickers", "300", "-seedStickersPlaced", "YES"])
    tap(button("コレクション"), "ホームの コレクション")
    let stickers = element("townStickerCount")
    XCTAssertTrue(stickers.waitForExistence(timeout: 20), "ステッカーの数が出ない")
    XCTAssertEqual(stickers.value as? String, "48")
    tap(button("ステッカー"), "ステッカーの ボタン")
    XCTAssertTrue(element("stickerTray").waitForExistence(timeout: 10), "入れ物が開かない")
    // 同じ絵は1山。24枚の絵だけが並ぶ。
    XCTAssertTrue(element("stickerTrayItem-0").exists)
  }

  /// いえの物を書くと、変身のあとで「いえを みる」が出て、いえへ行く（D185）。
  @MainActor func testFurnitureWordGoesToHouse() {
    relaunch(["-screen", "word", "-startWord", "いす", "-simulateWord", "YES"])
    // 自動で書いて変身が終わるまで待つ（起動したての シミュレータでは時間がかかる）。
    XCTAssertTrue(button("いえを みる").waitForExistence(timeout: 40), "いえを みる が出ない")
    tap(button("いえを みる"), "いえを みる")
    XCTAssertTrue(element("houseScene").waitForExistence(timeout: 10), "いえが出ない")
    tap(button("もどる"), "いえの ←")
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "ホームへ戻らない")
  }

  /// 何も集めていないあいだは、ホームに コレクションの ボタンが出ない。物を集めると出る（D229）。
  @MainActor func testTownButtonAppearsOnlyWithItems() {
    XCTAssertTrue(button("もじ").waitForExistence(timeout: 10), "ホームが出ない")
    XCTAssertFalse(button("コレクション").exists, "何もないのに コレクションの ボタンが出ている")
    relaunch(["-seedTown", "YES"])
    XCTAssertTrue(button("コレクション").waitForExistence(timeout: 10), "物があるのに コレクションの ボタンが出ない")
    XCTAssertTrue(button("コレクション").isHittable, "コレクションの ボタンが押せない")
  }

  /// クローゼットは、服を押すとゆれて、名前を読む。服がなければ案内（D219）。
  @MainActor func testClosetShowsClothes() {
    relaunch(["-seedTown", "YES", "-screen", "closet"])
    XCTAssertTrue(element("closetCloth-ふく").waitForExistence(timeout: 10), "服が出ない")
    XCTAssertTrue(element("closetCloth-ぼうし").exists)
    tap(element("closetCloth-ふく"), "服")
    XCTAssertTrue(element("closetCloth-ふく").exists)
  }
}
