import ContentModel
import Foundation
import PracticeKit
import RecordKit
import Testing

@testable import Mojimachi

/// おもちゃばこの「しまう」と、ステッカーの上限（D233）。
@Suite("しまう・ステッカーの上限", .serialized)
@MainActor
struct ToyBoxPutAwayTests {
  private func makeStore() -> ProgressStore {
    let defaults = UserDefaults(suiteName: "ToyBoxPutAwayTests-\(UUID().uuidString)")!
    return ProgressStore(records: RecordStore(url: nil, defaults: defaults), defaults: defaults)
  }

  @Test("しまうと置き場所が空き、箱の物は自動では出ない。新しい物は空きに出る。入れ物の物を出せる")
  func putAwayLeavesSlotEmpty() throws {
    let store = makeStore()
    let start = Date().addingTimeInterval(-3600)
    // こうえんの物は 8つまで。ちょうど 8つ置く。
    let words = [
      "ぶらんこ", "すべりだい", "こま", "たいこ", "ふうせん", "けんだま", "つみき", "もっきん",
    ]
    for (index, word) in words.enumerated() {
      store.place(
        PlacedObject(
          date: start.addingTimeInterval(Double(index)), word: word, symbol: word, kind: .plaything)
      )
    }
    #expect(store.board.shownCount([.park]) == 8)
    let first = try #require(store.placed.first)
    store.putAway(first.id)
    #expect(store.board.shownCount([.park]) == 7)
    #expect(store.board.boxed([.park]).map(\.id) == [first.id])
    // もう一度しまおうとしても、何も足さない。
    let rows = store.moves.count
    store.putAway(first.id)
    #expect(store.moves.count == rows)
    // 新しい物は、空いた所に出る。
    store.place(PlacedObject(date: Date(), word: "ぶらんこ", symbol: "swing", kind: .plaything))
    #expect(store.board.shownCount([.park]) == 8)
    // 入れ物の物を出すと、空きがなければ入れ替わる。
    store.takeOut(first.id)
    #expect(store.board.shownCount([.park]) == 8)
    #expect(store.board.boxed([.park]).count == 1)
  }

  @Test("ステッカーは、場所ごとの上限まで。こえると いちばん前に貼った1枚が入れ物にもどる")
  func stickerLimit() throws {
    let store = makeStore()
    store.debugSeedStickers(count: StickerBook.houseLimit + 3)
    for sticker in store.stickers { store.placeSticker(sticker.id, on: .house, x: 0.5, y: 0.5) }
    let placed = store.stickers.filter { $0.placement != nil }
    #expect(placed.count == StickerBook.houseLimit)
    #expect(store.stickers.count == StickerBook.houseLimit + 3)
    // いちばん前に貼った 3枚が、入れ物に もどっている。
    let loose = store.stickers.filter { $0.placement == nil }.map(\.id)
    #expect(Set(loose) == Set(store.stickers.prefix(3).map(\.id)))
  }
}
