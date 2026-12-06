import XCTest

/// 何も買っていない子の、ひらがなのことばの鍵（D223）。無料の30語だけ書ける。
/// ほかのことばは、ねむっている見た目で2枚まで。押すと「この ことばは まだ ねむっているよ」。価格は出ない。
/// 「おとなのひとへ」は、保護者用の確認を通ったあとだけ購入へ進む（D228）。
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
    XCTAssertTrue(button("おとなのひとへ").exists, "「おとなのひとへ」のボタンが出ない")
    XCTAssertFalse(button("おとなのひとに おねがいする").exists, "おねがいのボタンが残っている")
    XCTAssertFalse(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS '¥' OR label CONTAINS '円'"))
        .firstMatch.exists, "価格が出ている")
    // 押すと、カードが閉じて、保護者用の確認が出る。戻ると、何も出さずに ことばの画面へ。
    tap(button("おとなのひとへ"), "おとなのひとへ")
    XCTAssertTrue(app.staticTexts["保護者の方へ"].waitForExistence(timeout: 10), "確認の画面が出ない")
    XCTAssertTrue(waitUntilGone(title), "カードが閉じない")
    app.buttons["キャンセル"].tap()
    XCTAssertTrue(waitUntilGone(app.staticTexts["保護者の方へ"]), "確認が閉じない")
    XCTAssertTrue(button("ねこ").waitForExistence(timeout: 10), "ことばの画面へ戻らない")
    XCTAssertFalse(title.exists, "カードが残っている")
    XCTAssertFalse(app.staticTexts["おねがい できたよ"].exists)
    // 確認を通ると、購入の項目が開く。「ひらがなの ことば」のひとことが目立つ（D228）。
    tap(rabbit, "ねむっている うさぎ（2回目）")
    tap(button("おとなのひとへ"), "おとなのひとへ（2回目）")
    answerGate()
    XCTAssertTrue(app.navigationBars["購入"].waitForExistence(timeout: 10), "購入が開かない")
    let intent = app.staticTexts["purchaseIntent"].firstMatch
    XCTAssertTrue(intent.waitForExistence(timeout: 10), "開こうとしたものが出ない")
    XCTAssertEqual(intent.label, "お子さまがひらがなの ことばを開こうとしました")
    XCTAssertTrue(
      app.staticTexts["purchaseHighlight"].firstMatch.exists, "ひらがなの ことばのひとことが目立たない")
    // 閉じると、ことばの画面へ戻る。カードは出ない。
    app.buttons["閉じる"].firstMatch.tap()
    XCTAssertTrue(button("ねこ").waitForExistence(timeout: 10), "閉じたあと戻らない")
    XCTAssertFalse(title.exists)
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
