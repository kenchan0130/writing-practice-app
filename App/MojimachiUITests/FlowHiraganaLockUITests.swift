import XCTest

/// 何も買っていない子の、ひらがなのことばの鍵（D223）。無料の30語だけ書ける。
/// ほかのことばは、ねむっている見た目で2枚まで。押すと「この ことばは まだ ねむっているよ」。価格は出ない。
final class FlowHiraganaLockUITests: MojimachiUITestCase {
  private static let wordTitle = "この ことばは まだ ねむっているよ"

  @MainActor private func openIkimono() {
    tap(button("ことば"), "ホームの ことば")
    tap(button("おうち"), "おうち")
    tap(button("いえで かう いきもの"), "いえで かう いきもの")
    XCTAssertTrue(button("ねこ").waitForExistence(timeout: 10), "ことばのカードが出ない")
  }

  @MainActor func testSleepingWordOpensLockCardWithoutPrice() {
    openIkimono()
    // 無料の いぬ・ねこ は書ける。うさぎ は ねむっている（名前は出さない）。
    XCTAssertTrue(button("いぬ").exists)
    let rabbit = app.buttons["wordCard-うさぎ"].firstMatch
    XCTAssertTrue(rabbit.exists, "ねむっている うさぎ が出ない")
    XCTAssertEqual(rabbit.label, "かぎの かかった ことば")
    tap(rabbit, "ねむっている うさぎ")
    let title = app.staticTexts["lockTitle"]
    XCTAssertTrue(title.waitForExistence(timeout: 10), "鍵のカードが出ない")
    XCTAssertEqual(title.label, Self.wordTitle)
    XCTAssertTrue(button("おとなのひとに おねがいする").exists, "おねがいのボタンが出ない")
    XCTAssertFalse(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS '¥' OR label CONTAINS '円'"))
        .firstMatch.exists, "価格が出ている")
    // 1回目は「おねがい できたよ」。
    tap(button("おとなのひとに おねがいする"), "おねがい")
    XCTAssertEqual(title.label, "おねがい できたよ")
    // カードは自動で閉じる。同じ日の2回目は「おねがい したよ」（記録は増やさない）。
    XCTAssertTrue(
      app.buttons["lockClose"].firstMatch.waitForNonExistence(timeout: 10), "カードが閉じない")
    tap(rabbit, "ねむっている うさぎ（2回目）")
    XCTAssertTrue(title.waitForExistence(timeout: 10))
    XCTAssertEqual(title.label, Self.wordTitle)
    tap(button("おとなのひとに おねがいする"), "おねがい（2回目）")
    XCTAssertEqual(title.label, "おねがい したよ")
    XCTAssertTrue(
      app.buttons["lockClose"].firstMatch.waitForNonExistence(timeout: 10), "カードが閉じない")
  }

  /// 1画面に出る ねむっていることばは 2枚まで。ほかのことばは、見えない。
  @MainActor func testAtMostTwoSleepingCardsPerScreen() {
    tap(button("ことば"), "ホームの ことば")
    tap(button("どうぶつえん"), "どうぶつえん")
    tap(button("どうぶつえんの どうぶつ"), "どうぶつえんの どうぶつ")
    XCTAssertTrue(button("ぞう").waitForExistence(timeout: 10), "ことばのカードが出ない")
    let sleeping = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH 'wordCard-' AND label == 'かぎの かかった ことば'"))
    XCTAssertEqual(sleeping.count, 2, "ねむっているカードは2枚まで")
    XCTAssertTrue(button("きりん").exists)
  }

  /// しりとりの入口も ねむっている。押すと、同じ鍵のカード。
  @MainActor func testShiritoriEntranceIsAsleep() {
    tap(button("ことば"), "ホームの ことば")
    tap(revealButton("しりとり"), "ねむっている しりとり")
    let title = app.staticTexts["lockTitle"]
    XCTAssertTrue(title.waitForExistence(timeout: 10), "鍵のカードが出ない")
    XCTAssertEqual(title.label, Self.wordTitle)
    XCTAssertFalse(app.descendants(matching: .any)["shiritoriBoard"].firstMatch.exists)
    closeLockCard()
    XCTAssertTrue(button("えき").waitForExistence(timeout: 10), "まちの地図へ戻らない")
  }

  /// 何か1つ買うと、ひらがなのことばも しりとりも ひらく（買った家庭は、`FlowWordUITests` などで確かめる）。
  /// 字の鍵は、これまでどおり「もじ」の文言。
  @MainActor func testLetterLockKeepsLetterWording() {
    openMap()
    tap(button("カタカナ"), "カタカナの つまみ")
    tap(button("カ"), "鍵つきの カ")
    XCTAssertEqual(app.staticTexts["lockTitle"].label, "この もじは まだ ねむっているよ")
  }
}
