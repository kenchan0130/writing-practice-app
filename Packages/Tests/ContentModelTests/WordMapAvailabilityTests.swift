import Testing

@testable import ContentModel

/// 地図の出し分け（D223）: 開いている → おためし → ねむっている（2枚まで）。書けることばのないテーマは出さない。
@Suite("地図の出し分け（鍵つきのことば）")
struct WordMapAvailabilityTests {
  /// 無料のことばの代わりに使う、いくつかのことば（無料の30語の一部）。
  private static let free: Set<String> = [
    "でんしゃ", "くるま", "しょうぼうしゃ", "ひこうき", "いえ", "しんごう", "にじ", "ほし", "つき", "ぞう",
    "きりん", "うし", "くま", "いぬ", "ねこ", "ちょう", "さくら", "にんじん", "りんご", "おにぎり",
    "やま", "くじら", "かえる", "ぼうし", "にんじゃ", "いす", "て", "ぶらんこ", "たいこ", "はなび",
  ]

  /// 絵はすべてあるとして、ことばごとの状態を渡す。
  private func index() -> WordMapIndex { WordMapIndex(trialWords: ["バス"]) { _ in true } }

  @Test("並び: 開いている → おためし → ねむっている。ねむっているのは2枚まで")
  func orderAndCap() {
    let words = ["あ", "い", "う", "え", "お", "か"]
    let state: [String: WordAvailability] = [
      "あ": .locked, "い": .open, "う": .locked, "え": .trial, "お": .locked, "か": .open,
    ]
    let result = WordMapIndex.arranged(words, availability: { state[$0] ?? .locked })
    #expect(result == ["い", "か", "え", "あ", "う"])
    #expect(
      WordMapIndex.arranged(words, availability: { state[$0] ?? .locked }, maxLocked: 0)
        == ["い", "か", "え"])
  }

  @Test("ひらがなとカタカナを合わせて、ねむっているのは2枚まで")
  func hiraganaAndKatakanaTogether() {
    let theme = WordMap.theme(id: "norimono")
    let all = index().words(in: theme!)
    let shown = index().words(
      in: theme!, availability: { Self.free.contains($0) ? .open : .locked })
    let locked = shown.filter { !Self.free.contains($0) }
    #expect(locked.count == 2)
    #expect(all.count > shown.count)
    // 開いているものが先
    #expect(shown.prefix(shown.count - 2).allSatisfy { Self.free.contains($0) })
  }

  @Test("何も買っていない子: 書けることばのないテーマは出さない。場所は、どれも見える")
  func hidesThemesWithoutOpenWords() {
    let free: (String) -> WordAvailability = { Self.free.contains($0) ? .open : .locked }
    let index = index()
    // 「うさぎ」だけの鍵のテーマ（無料の語がない）は、出ない
    for place in WordMap.places {
      for theme in index.themes(in: place, availability: free) {
        #expect(index.words(in: theme).contains { free($0) != .locked }, "\(theme.id)")
      }
    }
    #expect(index.places(availability: free).map(\.id) == index.places.map(\.id))
    // 全部ねむっているなら、テーマも場所も出ない
    let asleep: (String) -> WordAvailability = { _ in .locked }
    #expect(index.places(availability: asleep).isEmpty)
    // 買えば、元のとおり
    let open: (String) -> WordAvailability = { _ in .open }
    #expect(index.places(availability: open).map(\.id) == index.places.map(\.id))
    for place in index.places {
      #expect(
        index.themes(in: place, availability: open).map(\.id) == index.themes(in: place).map(\.id))
    }
  }

  @Test("おためしのことばだけのテーマは出る（書けるので）")
  func trialCountsAsOpen() {
    let index = index()
    let state: (String) -> WordAvailability = { $0 == "バス" ? .trial : .locked }
    let norimono = WordMap.theme(id: "norimono")!
    #expect(index.words(in: norimono, availability: state).first == "バス")
    #expect(index.themes(in: WordMap.place(id: "eki")!, availability: state).contains(norimono))
  }

  @Test("ひとつのテーマに、えいごの ことばも同じ決まりで出る")
  func englishCapped() {
    let index = index()
    let theme = WordMap.theme(id: "ie-ikimono")!
    let shown = index.englishWords(
      in: theme, availability: { $0 == "cat" ? .trial : .locked })
    #expect(shown.first == "cat")
    #expect(shown.count <= 1 + WordMapIndex.maxLockedCards)
  }

  @Test("ずかん: ねむっていることばは全体で2枚まで。書いたことばは、あとで鍵がかかっても集めたまま。数は開いているものだけ")
  func zukan() {
    let index = index()
    let free: (String) -> WordAvailability = { Self.free.contains($0) ? .open : .locked }
    let sections = Zukan.sections(index: index, writtenCounts: [:], availability: free)
    let entries = sections.flatMap(\.entries)
    #expect(entries.filter { $0.state == .locked }.count == 2)
    #expect(sections.allSatisfy { section in section.entries.contains { $0.state != .locked } })
    let open = Zukan.openWords(in: sections)
    #expect(open.isSubset(of: Self.free))
    #expect(open.count == Self.free.count)
    // うさぎを書いたことがあれば、鍵がかかっていても、書いたこととして出る
    let written = Zukan.sections(index: index, writtenCounts: ["うさぎ": 2], availability: free)
    let rabbit = written.flatMap(\.entries).first { $0.word == "うさぎ" }
    #expect(rabbit?.state == .written(stars: 2))
    #expect(Zukan.openWords(in: written).contains("うさぎ"))
  }
}
