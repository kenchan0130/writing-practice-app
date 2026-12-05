import Testing

@testable import PracticeKit

@Suite("決まった乱数")
struct SeededGeneratorTests {
  @Test("種は、起動しても同じ（決まった値）")
  func seedIsStable() {
    #expect(SeededGenerator.seed(from: "") == 0xCBF2_9CE4_8422_2325)
    #expect(SeededGenerator.seed(from: "a") == 0xAF63_DC4C_8601_EC8C)
    var a = SeededGenerator(seed: 42)
    var b = SeededGenerator(seed: 42)
    #expect((0..<10).map { _ in a.next() } == (0..<10).map { _ in b.next() })
  }

  @Test("種が違えば、並びも違う")
  func differentSeeds() {
    var a = SeededGenerator(seed: 1)
    var b = SeededGenerator(seed: 2)
    #expect((0..<5).map { _ in a.next() } != (0..<5).map { _ in b.next() })
  }
}
