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

  /// `count` 枚を手に入れて、`surface` に 1枚ずつ（手に入れた順に）貼る。行は 1つの配列にして返す。
  private func stuck(_ count: Int, on surface: StickerEvent.Surface = .town) -> (
    events: [StickerEvent], ids: [UUID]
  ) {
    var events: [StickerEvent] = []
    var ids: [UUID] = []
    for n in 0..<count {
      let star = StickerEvent(
        date: now.addingTimeInterval(Double(n)), action: .earned, sticker: "hoshi")
      ids.append(star.id)
      events.append(star)
      events += StickerBook.placeEvents(
        star.id, on: surface, x: 0.5, y: 0.5, events: events,
        date: now.addingTimeInterval(Double(n)))
    }
    return (events, ids)
  }

  @Test("上限は まち 48・いえ 16・ずかん 16")
  func limits() {
    #expect(StickerBook.limit(for: .town) == 48)
    #expect(StickerBook.limit(for: .house) == 16)
    #expect(StickerBook.limit(for: .zukan) == 16)
  }

  @Test("上限まで貼っても、押し出されない。1枚こえると、いちばん前に貼った1枚が入れ物にもどる（なくならない）")
  func overLimit() {
    let full = stuck(16, on: .house)
    #expect(full.events.filter { $0.action == .removed }.isEmpty)
    #expect(StickerBook.owned(full.events).allSatisfy { $0.placement != nil })
    var events = full.events
    let extra = StickerEvent(date: now.addingTimeInterval(100), action: .earned, sticker: "heart")
    events.append(extra)
    let rows = StickerBook.placeEvents(
      extra.id, on: .house, x: 0.2, y: 0.2, events: events, date: now.addingTimeInterval(100))
    #expect(rows.map(\.action) == [.placed, .removed])
    #expect(rows[1].itemID == full.ids[0])
    events += rows
    let owned = StickerBook.owned(events)
    #expect(owned.count == 17)
    #expect(owned.filter { $0.placement != nil }.count == 16)
    #expect(owned.first { $0.id == full.ids[0] }?.placement == nil)
    #expect(owned.first { $0.id == extra.id }?.placement?.surface == .house)
    // ほかの場所の上限は べつ。
    #expect(StickerBook.owned(stuck(48, on: .town).events).allSatisfy { $0.placement != nil })
  }

  @Test("貼りなおしても、押し出されない（場所が同じなら枚数は増えない）")
  func replace() {
    let full = stuck(16, on: .zukan)
    let rows = StickerBook.placeEvents(
      full.ids[3], on: .zukan, x: 0.9, y: 0.9, events: full.events,
      date: now.addingTimeInterval(100))
    #expect(rows.count == 1)
    #expect(
      StickerBook.placeEvents(UUID(), on: .town, x: 0, y: 0, events: full.events, date: now).isEmpty
    )
  }

  @Test("2台の行が合わさって上限をこえても、新しく貼った N 枚だけが貼ってある（行の順に関係しない）")
  func mergedOverLimit() {
    let a = stuck(16, on: .house)
    // もう1台: 同じ場所に、あとから 10枚（それぞれ 押し出しは 知らない）。
    var b: [StickerEvent] = []
    var bIDs: [UUID] = []
    for n in 0..<10 {
      let star = StickerEvent(
        date: now.addingTimeInterval(1000 + Double(n)), action: .earned, sticker: "heart")
      bIDs.append(star.id)
      b.append(star)
      b.append(
        StickerEvent(
          date: now.addingTimeInterval(1000.5 + Double(n)), action: .placed, itemID: star.id,
          surface: .house, x: 0.3, y: 0.3))
    }
    let merged = StickerBook.owned(a.events + b)
    #expect(merged.filter { $0.placement != nil }.count == 16)
    // 新しい 10枚と、前の台の 新しい 6枚。
    #expect(Set(merged.filter { $0.placement != nil }.map(\.id)) == Set(bIDs + a.ids.suffix(6)))
    #expect(
      Set(StickerBook.owned((b + a.events).reversed()).filter { $0.placement != nil }.map(\.id))
        == Set(bIDs + a.ids.suffix(6)))
  }

  @Test("上限で隠れていた1枚は、1枚はがしても戻らない（はがした行も足す）")
  func hiddenStaysHidden() {
    let a = stuck(16, on: .house)
    var b: [StickerEvent] = []
    var bIDs: [UUID] = []
    for n in 0..<3 {
      let star = StickerEvent(
        date: now.addingTimeInterval(1000 + Double(n)), action: .earned, sticker: "heart")
      bIDs.append(star.id)
      b.append(star)
      b.append(
        StickerEvent(
          date: now.addingTimeInterval(1000.5 + Double(n)), action: .placed, itemID: star.id,
          surface: .house, x: 0.3, y: 0.3))
    }
    let events = a.events + b
    let rows = StickerBook.removeEvents(
      bIDs[2], events: events, date: now.addingTimeInterval(2000))
    #expect(rows.count == 4)
    let after = StickerBook.owned(events + rows)
    #expect(after.filter { $0.placement != nil }.count == 15)
    #expect(after.first { $0.id == a.ids[0] }?.placement == nil)
    #expect(after.first { $0.id == a.ids[3] }?.placement != nil)
    #expect(StickerBook.removeEvents(UUID(), events: events, date: now).isEmpty)
  }
}
