import Foundation
import Testing

@testable import RecordKit

@Suite("ステッカーの記録（§3.3・D54）")
struct StickerTests {
  let now = Date(timeIntervalSince1970: 1_800_000_000)
  var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    return calendar
  }

  private func earned(_ sticker: String, ago: TimeInterval, id: UUID = UUID()) -> StickerEvent {
    StickerEvent(id: id, date: now.addingTimeInterval(-ago), action: .earned, sticker: sticker)
  }

  @Test("手に入れた順に並ぶ。貼っていなければ、入れ物の中")
  func ownedInOrder() {
    let events = [earned("hana", ago: 10), earned("hoshi", ago: 100)]
    let owned = StickerBook.owned(events)
    #expect(owned.map(\.sticker) == ["hoshi", "hana"])
    #expect(owned.allSatisfy { $0.placement == nil })
  }

  @Test("貼る・場所を変える・はがす は、いちばん新しい行が勝つ")
  func latestPlacementWins() {
    let star = earned("hoshi", ago: 100)
    let place = StickerEvent(
      date: now.addingTimeInterval(-50), action: .placed, itemID: star.id, surface: .town, x: 1.5,
      y: 0.7)
    let move = StickerEvent(
      date: now.addingTimeInterval(-40), action: .placed, itemID: star.id, surface: .zukan, x: 0.2,
      y: 0.3)
    let remove = StickerEvent(
      date: now.addingTimeInterval(-30), action: .removed, itemID: star.id)
    #expect(
      StickerBook.owned([star, place])[0].placement
        == StickerPlacement(surface: .town, x: 1.5, y: 0.7))
    // 行の並びが ばらばらでも同じ（2台の iPad の行を合わせたとき）。
    #expect(
      StickerBook.owned([move, place, star])[0].placement
        == StickerPlacement(surface: .zukan, x: 0.2, y: 0.3))
    #expect(StickerBook.owned([remove, move, star, place])[0].placement == nil)
    // はがしたあとで貼れば、また貼ってある。
    let again = StickerEvent(
      date: now.addingTimeInterval(-10), action: .placed, itemID: star.id, surface: .town, x: 0.1,
      y: 0.9)
    #expect(StickerBook.owned([remove, again, star])[0].placement?.surface == .town)
  }

  @Test("同じ ID の行は 1つ。知らないステッカーの行は数えない")
  func duplicatesAndUnknown() {
    let star = earned("hoshi", ago: 100)
    let stray = StickerEvent(date: now, action: .placed, itemID: UUID(), surface: .town)
    let owned = StickerBook.owned([star, star, stray])
    #expect(owned.count == 1)
    #expect(owned[0].placement == nil)
  }

  @Test("同じ絵のステッカーを 2枚持てる（別々に貼れる）")
  func twoOfTheSame() {
    let first = earned("hoshi", ago: 200)
    let second = earned("hoshi", ago: 100)
    let place = StickerEvent(
      date: now, action: .placed, itemID: second.id, surface: .town, x: 1, y: 0.5)
    let owned = StickerBook.owned([first, second, place])
    #expect(owned.map(\.id) == [first.id, second.id])
    #expect(owned[0].placement == nil)
    #expect(owned[1].placement != nil)
  }

  @Test("時間が同じ行は、行の ID の順で決まる（どの iPad でも同じ）")
  func tieBreak() {
    let star = earned("hoshi", ago: 100)
    let a = StickerEvent(
      id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, date: now, action: .placed,
      itemID: star.id, surface: .town, x: 1, y: 0.1)
    let b = StickerEvent(
      id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, date: now, action: .removed,
      itemID: star.id)
    #expect(StickerBook.owned([star, a, b])[0].placement == nil)
    #expect(StickerBook.owned([b, a, star])[0].placement == nil)
  }

  /// きょうの `seconds` 秒前に書いた字を `count` 字（古い順）。
  private func letters(_ count: Int, from ago: TimeInterval = 3_000) -> [Date] {
    (0..<count).map { now.addingTimeInterval(-ago + Double($0)) }
  }

  @Test("字を書き終えた記録だけ数える。1字を ②③④ で通っても 1つ（D214）")
  func finishedLettersOnly() {
    func record(
      _ id: String, _ stage: CharacterRecord.Stage, passed: Bool = true, word: String? = nil,
      at second: Double
    ) -> CharacterRecord {
      CharacterRecord(
        date: now.addingTimeInterval(second), characterID: id, stage: stage, passed: passed,
        word: word)
    }
    // 1字を ② → ③ → ④ と通った: 数えるのは ④ の1つだけ。
    let letter = [
      record("hira.3042", .nazoru, at: 1), record("hira.3042", .usuku, at: 2),
      record("hira.3042", .jibunde, at: 3),
    ]
    #expect(StickerBook.finishedLetterDates(letter) == [now.addingTimeInterval(3)])
    // ④ で合わなかった行・戻った行は数えない。
    let misses = [
      record("hira.3042", .jibunde, passed: false, at: 1),
      record("hira.3042", .usuku, passed: false, at: 2),
    ]
    #expect(StickerBook.finishedLetterDates(misses).isEmpty)
    // ことばの中の字は、1字ごとに1つ（どの段階でも。書けずに進んだ字は数えない）。
    let word = [
      record("hira.3044", .nazoru, word: "いぬ", at: 1),
      record("hira.306c", .usuku, passed: false, word: "いぬ", at: 2),
      record("hira.306c", .jibunde, word: "いぬ", at: 3),
    ]
    #expect(
      StickerBook.finishedLetterDates(word)
        == [now.addingTimeInterval(1), now.addingTimeInterval(3)])
    // 3回通った字が 1字でも、箱は 5字ぶん貯まるまで あかない。
    var thrice: [CharacterRecord] = []
    for index in 0..<4 {
      let id = "hira.\(index)"
      let base = Double(index * 10)
      thrice.append(record(id, .nazoru, at: base + 1))
      thrice.append(record(id, .usuku, at: base + 2))
      thrice.append(record(id, .jibunde, at: base + 3))
    }
    #expect(
      StickerBook.boxState(
        letters: StickerBook.finishedLetterDates(thrice), events: [],
        now: now.addingTimeInterval(100),
        calendar: calendar) == .notYet)
  }

  @Test("字を 5字書くごとに、箱が 1つ あく。1日に 3つまで（D214）")
  func boxPerFiveLetters() {
    let cal = calendar
    #expect(
      StickerBook.boxState(letters: letters(4), events: [], now: now, calendar: cal) == .notYet)
    #expect(
      StickerBook.boxState(letters: letters(5), events: [], now: now, calendar: cal) == .ready)
    // 1つ あけたら、そのあと さらに 5字書くまで あかない（あけたあとの 4字では、あけられない）。
    let first = StickerEvent(date: now.addingTimeInterval(-100), action: .earned, sticker: "hoshi")
    #expect(
      StickerBook.boxState(
        letters: letters(5) + letters(4, from: 50), events: [first], now: now, calendar: cal)
        == .opened)
    #expect(
      StickerBook.boxState(
        letters: letters(5) + letters(5, from: 50), events: [first], now: now, calendar: cal)
        == .ready)
    // 3つ あけたら、字を いくら書いても、きょうは もう あかない。
    let events = (0..<3).map {
      StickerEvent(
        date: now.addingTimeInterval(-Double(100 - $0)), action: .earned, sticker: "hoshi")
    }
    #expect(
      StickerBook.boxState(letters: letters(40), events: events, now: now, calendar: cal) == .opened
    )
  }

  @Test("あけないまま たくさん書いても、箱は たまらない。あけた時までの字から次を数える")
  func boxesDoNotPile() {
    let cal = calendar
    // 12字書いて、まだ あけていない: 待っているのは 1つ。
    #expect(
      StickerBook.boxState(letters: letters(12), events: [], now: now, calendar: cal) == .ready)
    // 12字のあとで あけた: 次は 15字目まで あかない（12字で あけたので、すぐ また あくことはない）。
    let opened = StickerEvent(date: now.addingTimeInterval(-10), action: .earned, sticker: "hoshi")
    #expect(
      StickerBook.boxState(letters: letters(12), events: [opened], now: now, calendar: cal)
        == .opened)
    #expect(
      StickerBook.boxState(
        letters: letters(12) + letters(2, from: 5), events: [opened], now: now, calendar: cal)
        == .opened)
    #expect(
      StickerBook.boxState(
        letters: letters(12) + letters(3, from: 5), events: [opened], now: now, calendar: cal)
        == .ready)
  }

  @Test("きのう書いた字と、きのうの箱は、きょうに数えない。貼った行も数えない")
  func boxNextDay() {
    let cal = calendar
    let start = cal.startOfDay(for: now)
    let yesterday = StickerEvent(
      date: start.addingTimeInterval(-1), action: .earned, sticker: "hoshi")
    let placedToday = StickerEvent(
      date: now, action: .placed, itemID: yesterday.id, surface: .town, x: 0, y: 0)
    let events = [yesterday, placedToday]
    let old = (0..<20).map { start.addingTimeInterval(-Double($0 + 5)) }
    #expect(StickerBook.boxState(letters: old, events: events, now: now, calendar: cal) == .notYet)
    #expect(
      StickerBook.boxState(letters: old + letters(5), events: events, now: now, calendar: cal)
        == .ready)
    // 日が変わる ちょうどの行は、きょうの分。
    let midnight = StickerEvent(date: start, action: .earned, sticker: "hana")
    #expect(
      StickerBook.boxState(letters: letters(4), events: [midnight], now: now, calendar: cal)
        == .opened)
  }

  @Test("字が 0 でも壊れない。いえの なかにも貼れる")
  func houseSurface() {
    #expect(StickerBook.boxState(letters: [], events: [], now: now, calendar: calendar) == .notYet)
    let star = StickerEvent(date: now.addingTimeInterval(-60), action: .earned, sticker: "hoshi")
    let placed = StickerEvent(
      date: now, action: .placed, itemID: star.id, surface: .house, x: 0.4, y: 0.7)
    #expect(
      StickerBook.owned([star, placed])[0].placement
        == StickerPlacement(surface: .house, x: 0.4, y: 0.7))
    #expect(StickerEvent.Surface(rawValue: "house") == .house)
  }

  @Test("貼る位置は、貼るところの中におさめる")
  func clamp() {
    #expect(StickerBook.clamped(x: -1, y: 2) == (0, 1))
    #expect(StickerBook.clamped(x: 3.5, y: 0.4, maxX: 3) == (3, 0.4))
    #expect(StickerBook.clamped(x: .nan, y: .infinity) == (0, 0))
  }
}
