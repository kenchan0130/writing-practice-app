import ContentModel
import Foundation
import Testing

@testable import EntitlementKit

@Suite("課金の権利")
struct EntitlementsTests {
  static let early = Date(timeIntervalSince1970: 1_800_000_000)
  static let rise = Date(timeIntervalSince1970: 1_900_000_000)
  static let late = Date(timeIntervalSince1970: 1_950_000_000)

  @Test("何も持っていなければ、ひらがなだけ。商品は「ぜんぶ」が上で、パック2つ（D95）")
  func nothing() {
    let e = Entitlements(purchases: [])
    #expect(e.isUnlocked(.hiragana))
    #expect(!e.isUnlocked(.katakana))
    #expect(e.offers == [.allOpen, .katakanaPack, .abcPack])
    #expect(e.unlockedScriptCount == 1)
  }

  @Test("パック1つなら、その文字が開き、商品は持っている人向けの「ぜんぶ」だけ（D95）")
  func onePack() {
    let e = Entitlements(purchases: [
      Purchase(product: .katakanaPack, originalPurchaseDate: Self.early)
    ])
    #expect(e.isUnlocked(.katakana))
    #expect(!e.isUnlocked(.abc))
    #expect(e.offers == [.allOpenForOneOwner])
  }

  @Test("どの「ぜんぶ」でも全部開き、パックを返金しても続く（D89）")
  func allOpenSurvivesRefund() {
    let e = Entitlements(purchases: [
      Purchase(product: .katakanaPack, originalPurchaseDate: Self.early, revoked: true),
      Purchase(product: .allOpenForOneOwner, originalPurchaseDate: Self.early),
    ])
    #expect(e.allOpen)
    #expect(e.isUnlocked(.abc))
    #expect(e.offers.isEmpty)
    #expect(e.unlockedScriptCount == Script.allCases.count)
  }

  @Test("値上げ前に2つのパックを両方持っていれば「ぜんぶ」と同じ（D96）")
  func bothPacksBeforeRise() {
    let both = [
      Purchase(product: .katakanaPack, originalPurchaseDate: Self.early),
      Purchase(product: .abcPack, originalPurchaseDate: Self.early),
    ]
    #expect(Entitlements(purchases: both, priceRiseDate: Self.rise).allOpen)
    #expect(Entitlements(purchases: both).allOpen, "値上げの日が決まる前")
  }

  @Test("値上げ後に2つめを買っても「ぜんぶ」にはならない（D96）")
  func secondPackAfterRise() {
    let e = Entitlements(
      purchases: [
        Purchase(product: .katakanaPack, originalPurchaseDate: Self.early),
        Purchase(product: .abcPack, originalPurchaseDate: Self.late),
      ], priceRiseDate: Self.rise)
    #expect(!e.allOpen)
    #expect(e.isUnlocked(.katakana) && e.isUnlocked(.abc))
  }

  @Test("返金したパックは開かない")
  func refundedPack() {
    let e = Entitlements(purchases: [
      Purchase(product: .abcPack, originalPurchaseDate: Self.early, revoked: true)
    ])
    #expect(!e.isUnlocked(.abc))
    #expect(e.offers == [.allOpen, .katakanaPack, .abcPack])
  }

  @Test("鍵がかかっていても、おためしの字とおためしのことばの中は書ける（D90・D94）")
  func trial() {
    let e = Entitlements(purchases: [])
    #expect(e.canWrite("ニ", in: .katakana))
    #expect(!e.canWrite("バ", in: .katakana))
    #expect(e.canWrite("バ", in: .katakana, insideTrialWord: true))
    #expect(e.canWrite("7", in: .abc))
    #expect(!e.canWrite("A", in: .abc))
    #expect(Trial.word(for: .katakana) == "バス")
  }

  @Test("ABC のパックの情報（pack.json）のおためし・商品が、権利の決まりと同じ（D94・D180）")
  func abcPackInfoMatches() throws {
    let url = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent("Content/Packs/abc/pack.json")
    let object = try #require(
      try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    let trial = try #require(object["trial"] as? [String: Any])
    #expect(
      trial["characters"] as? [String] == Trial.characters(for: .abc).map { String($0) })
    #expect(trial["word"] as? String == Trial.word(for: .abc))
    #expect(object["product"] as? String == ProductID.abcPack.rawValue)
    #expect(object["script"] as? String == Script.abc.rawValue)
  }

  @Test("どの順で買っても合計は同じ（D91）")
  func samePriceAnyOrder() {
    #expect(ProductID.allOpen.yen == ProductID.katakanaPack.yen + ProductID.allOpenForOneOwner.yen)
    #expect(ProductID.katakanaPack.yen + ProductID.abcPack.yen == ProductID.allOpen.yen)
  }
}

@Suite("ことばの鍵（D90・D93・D199）")
struct WordEntitlementsTests {
  static let early = Date(timeIntervalSince1970: 1_800_000_000)

  @Test("ひらがなのことばは、無料の30語だけ書ける（D223）")
  func hiragana() {
    let none = Entitlements(purchases: [])
    #expect(none.canWrite(word: "ねこ", in: .hiragana))
    #expect(!none.canWrite(word: "うさぎ", in: .hiragana))
  }

  @Test("おためしのことば（バス・cat）は、パックがなくても書ける。ほかは鍵")
  func trialWordsOpen() {
    let none = Entitlements(purchases: [])
    #expect(none.canWrite(word: "バス", in: .katakana))
    #expect(!none.canWrite(word: "パトカー", in: .katakana))
    #expect(none.canWrite(word: "cat", in: .abc))
    #expect(!none.canWrite(word: "dog", in: .abc))
    #expect(Trial.isTrialWord("バス", in: .katakana))
    #expect(!Trial.isTrialWord("バス", in: .abc))
    #expect(Trial.words == ["バス", "cat"])
  }

  @Test("バスは、カタカナパックを買ったら、ほかのカタカナのことばも書ける")
  func ownedPack() {
    let kata = Entitlements(purchases: [
      Purchase(product: .katakanaPack, originalPurchaseDate: Self.early)
    ])
    #expect(kata.canWrite(word: "パトカー", in: .katakana))
    // カタカナのパックでは、英語は開かない
    #expect(!kata.canWrite(word: "dog", in: .abc))
    let abc = Entitlements(purchases: [
      Purchase(product: .abcPack, originalPurchaseDate: Self.early)
    ])
    #expect(abc.canWrite(word: "dog", in: .abc))
    #expect(!abc.canWrite(word: "パトカー", in: .katakana))
    let all = Entitlements(purchases: [
      Purchase(product: .allOpen, originalPurchaseDate: Self.early)
    ])
    #expect(all.canWrite(word: "パトカー", in: .katakana))
    #expect(all.canWrite(word: "dog", in: .abc))
  }

  @Test("おためしの字だけでできたことばも、おためしのことばでなければ鍵（字のおためしは、字の練習のもの）")
  func trialCharactersDoNotOpenWords() {
    let none = Entitlements(purchases: [])
    // ニ・ト・ロ・コ・ハ はおためしの字だが、ことばは開かない
    #expect(!none.canWrite(word: "ニコ", in: .katakana))
    #expect(!none.canWrite(word: "ハト", in: .katakana))
    #expect(!none.canWrite(word: "", in: .katakana))
    // 字としては書ける
    #expect(none.canWrite("ニ", in: .katakana))
    // 買えば開く
    let kata = Entitlements(purchases: [
      Purchase(product: .katakanaPack, originalPurchaseDate: Self.early)
    ])
    #expect(kata.canWrite(word: "ニコ", in: .katakana))
  }

  @Test("すうじ あそびは、パックを持っているか「1」だけ（7・4 は字のおためしだが、あそびは1だけ）")
  func numberPlay() {
    let none = Entitlements(purchases: [])
    #expect(none.canPlayNumber("1"))
    for digit in "0234567 89" where digit != " " {
      #expect(!none.canPlayNumber(digit), "\(digit)")
    }
    #expect(none.canWrite("7", in: .abc))
    let abc = Entitlements(purchases: [
      Purchase(product: .abcPack, originalPurchaseDate: Self.early)
    ])
    #expect("0123456789".allSatisfy { abc.canPlayNumber($0) })
    let kata = Entitlements(purchases: [
      Purchase(product: .katakanaPack, originalPurchaseDate: Self.early)
    ])
    #expect(!kata.canPlayNumber("3"))
    let all = Entitlements(purchases: [
      Purchase(product: .allOpen, originalPurchaseDate: Self.early)
    ])
    #expect(all.canPlayNumber("9"))
  }
}

@Suite("ひらがなのことばの鍵（D223）")
struct HiraganaWordLockTests {
  static let early = Date(timeIntervalSince1970: 1_800_000_000)
  static let locked = "うさぎ"

  private func owning(_ product: ProductID, revoked: Bool = false) -> Entitlements {
    Entitlements(purchases: [
      Purchase(product: product, originalPurchaseDate: Self.early, revoked: revoked)
    ])
  }

  @Test("何も持っていない: 無料の30語だけ。ほかは鍵で、鍵の先は「ひらがなのことば」")
  func noPurchase() {
    let none = Entitlements(purchases: [])
    #expect(!none.hiraganaWordsOpen)
    for word in FreeWords.words { #expect(none.canWrite(word: word, in: .hiragana), "\(word)") }
    #expect(!none.canWrite(word: Self.locked, in: .hiragana))
    #expect(none.lockTarget(word: Self.locked, in: .hiragana) == .hiraganaWords)
    #expect(none.lockTarget(word: "ねこ", in: .hiragana) == nil)
    #expect(none.lockTarget(word: "パトカー", in: .katakana) == .script(.katakana))
    #expect(none.lockTarget(word: "dog", in: .abc) == .script(.abc))
    #expect(none.lockTarget(word: "バス", in: .katakana) == nil)
    // ひらがなの字は、いつも無料
    #expect(none.isUnlocked(.hiragana))
  }

  @Test("どの購入でも、ひらがなのことばが全部開く。文字の種類は、買ったものだけ")
  func anyPurchaseOpens() {
    for product in ProductID.allCases {
      let e = owning(product)
      #expect(e.hiraganaWordsOpen, "\(product)")
      #expect(e.canWrite(word: Self.locked, in: .hiragana), "\(product)")
      #expect(e.lockTarget(word: Self.locked, in: .hiragana) == nil)
    }
    let kata = owning(.katakanaPack)
    #expect(kata.isUnlocked(.katakana) && !kata.isUnlocked(.abc))
    let abc = owning(.abcPack)
    #expect(abc.canWrite(word: Self.locked, in: .hiragana))
    #expect(!abc.canWrite(word: "パトカー", in: .katakana))
  }

  @Test("返金: 最後の購入がなくなると、また鍵（無料の30語は残る）。ほかの購入があれば開いたまま")
  func refundRelocks() {
    let refunded = owning(.katakanaPack, revoked: true)
    #expect(!refunded.hiraganaWordsOpen)
    #expect(!refunded.canWrite(word: Self.locked, in: .hiragana))
    #expect(refunded.canWrite(word: "ねこ", in: .hiragana))
    let one = Entitlements(purchases: [
      Purchase(product: .katakanaPack, originalPurchaseDate: Self.early, revoked: true),
      Purchase(product: .abcPack, originalPurchaseDate: Self.early),
    ])
    #expect(one.hiraganaWordsOpen)
  }

  @Test("おねがいの記録の名前は、行き来できる")
  func wishItem() {
    #expect(LockTarget.hiraganaWords.wishItem == "hiraganaWords")
    #expect(LockTarget.script(.katakana).wishItem == "katakana")
    for target: LockTarget in [.hiraganaWords, .script(.katakana), .script(.abc)] {
      #expect(LockTarget(wishItem: target.wishItem) == target)
    }
    #expect(LockTarget(wishItem: "hiragana") == nil)
    #expect(LockTarget(wishItem: "あ") == nil)
  }
}

@Suite("無料のことば（D223）")
struct FreeWordsTests {
  @Test("ちょうど30語で、重なりがない")
  func count() {
    #expect(FreeWords.words.count == 30)
    #expect(Set(FreeWords.words).count == 30)
    #expect(FreeWords.count == FreeWords.words.count)
  }

  @Test("どれも、ひらがなのことばとして カタログにある")
  func inCatalog() {
    for word in FreeWords.words {
      let entry = WordCatalog.entry(for: word)
      #expect(entry != nil, "\(word)")
      #expect(entry?.script == .hiragana, "\(word)")
    }
  }

  @Test("どの場所にも、無料のことばがある（場所は、どれも見える）")
  func coversEveryPlace() {
    let placed = Set(
      WordMap.themes.filter { $0.words.contains(where: FreeWords.contains) }.map(\.placeID))
    for place in WordMap.places {
      // 絵のあることばがある場所だけを確かめる（ことばの無い場所は、地図にも出ない）。
      let hasWords = WordMap.themes.contains { $0.placeID == place.id && !$0.words.isEmpty }
      if hasWords { #expect(placed.contains(place.id), "\(place.id)") }
    }
  }

  @Test("ことばの種類も、ぜんぶ そろう")
  func coversEveryKind() {
    let kinds = Set(FreeWords.words.compactMap { WordCatalog.entry(for: $0)?.kind })
    #expect(kinds == Set(WordKind.allCases))
  }
}

@Suite("購入の控え")
struct PurchaseCodableTests {
  @Test("購入は、書き出して読み戻せる（取り消しの印も）")
  func roundTrip() throws {
    let purchases = [
      Purchase(product: .allOpen, originalPurchaseDate: Date(timeIntervalSince1970: 1_800_000_000)),
      Purchase(
        product: .abcPack, originalPurchaseDate: Date(timeIntervalSince1970: 1_800_000_100),
        revoked: true),
    ]
    let data = try JSONEncoder().encode(purchases)
    #expect(try JSONDecoder().decode([Purchase].self, from: data) == purchases)
  }
}
