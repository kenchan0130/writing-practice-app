import Testing

@testable import RecordKit

@Suite("字の育ち方の名前（D151）")
struct GrowthTests {
  @Test("地図の4つの状態に、たね・め・つぼみ・はなの名前が付く")
  func names() {
    #expect(MapState.notYet.growth.name == "たね")
    #expect(MapState.practicing.growth.name == "め")
    #expect(MapState.traced.growth.name == "つぼみ")
    #expect(MapState.wroteAlone.growth.name == "はな")
    #expect(GrowthStage.allCases.map(\.meaning) == ["まだ", "れんしゅうちゅう", "なぞって かけた", "ひとりで かけた"])
  }
}
