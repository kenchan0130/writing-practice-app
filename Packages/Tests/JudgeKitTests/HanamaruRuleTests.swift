import ContentModel
import Foundation
import Testing

@testable import JudgeKit

/// 合格 = はなまる、はじめて・なれてきた をゆるくしたあとの効き方（D232）。
@Suite("はなまるの決まりとゆるめた判定")
struct HanamaruRuleTests {
  static let sample = Array("あいうえおかきくけこさしすせそたちつてとなにぬねの")

  @Test("合格したら、かならず はなまる（1つ上の設定は見ない）")
  func passIsAlwaysHanamaru() throws {
    for char in Self.sample {
      let data = try JudgeTests.character(char)
      let judge = Judge(character: data)
      for preset in JudgePreset.allCases {
        let lines = Judge.jittered(JudgeTests.modelLines(data), amplitude: 30, phase: 1)
        let result = judge.judge(written: lines, preset: preset)
        if result.passed { #expect(result.rating == .hanamaru, "\(char) \(preset)") }
      }
    }
  }

  @Test("余裕のある書きぶりは きらきら。評価は変わらない")
  func sparkleOnlyForRoomyWriting() throws {
    let data = try JudgeTests.character("き")
    let judge = Judge(character: data)
    let clean = judge.judge(written: JudgeTests.modelLines(data), preset: .hajimete)
    #expect(clean.rating == .hanamaru)
    #expect(clean.sparkle)
    let rough = Judge.jittered(JudgeTests.modelLines(data), amplitude: 60, phase: 0)
    let result = judge.judge(written: rough, preset: .hajimete)
    // きらきらがあってもなくても、評価は はなまるのまま。
    if result.passed { #expect(result.rating == .hanamaru) }
  }

  @Test("はじめて は、ぶれ50 + 1画を100ずらしても、9割以上が合格")
  func hajimeteIsKind() throws {
    var passed = 0
    var total = 0
    for char in Self.sample {
      let data = try JudgeTests.character(char)
      guard data.strokes.count > 1 else { continue }
      for phase in 0..<4 {
        var lines = Judge.jittered(JudgeTests.modelLines(data), amplitude: 50, phase: phase)
        let longest = lines.indices.max { lines[$0].count < lines[$1].count }!
        lines[longest] = lines[longest].map { Point($0.x + 100, $0.y) }
        total += 1
        if Judge(character: data).judge(written: lines, preset: .hajimete).passed { passed += 1 }
      }
    }
    #expect(Double(passed) / Double(total) >= 0.9, "\(passed)/\(total)")
  }

  @Test("長い画を半分で止めたら、ほとんど不合格（形が60以上変わった字のうち、合格は15%以下。短い画の字は半分でも形が残る）")
  func halfStrokeFails() throws {
    for preset in [JudgePreset.hajimete, .naretekita] {
      var passed = 0
      var total = 0
      for char in Self.sample {
        let data = try JudgeTests.character(char)
        let original = JudgeTests.modelLines(data)
        var lines = original
        let longest = lines.indices.max { lines[$0].count < lines[$1].count }!
        guard lines[longest].count > 20 else { continue }
        lines[longest] = Array(lines[longest].prefix(lines[longest].count / 2))
        guard Judge.deviation(original[longest], lines[longest]) >= 60 else { continue }
        total += 1
        if Judge(character: data).judge(written: lines, preset: preset).passed { passed += 1 }
      }
      #expect(total > 10)
      #expect(Double(passed) / Double(max(total, 1)) <= 0.15, "\(preset): \(passed)/\(total)")
    }
  }

  @Test("書き順のちがい・向きのぎゃく・鏡の字は、これまでどおり不合格")
  func orderDirectionMirrorStillFail() throws {
    let data = try JudgeTests.character("き")
    let judge = Judge(character: data)
    var swapped = JudgeTests.modelLines(data)
    swapped.swapAt(0, 1)
    #expect(!judge.judge(written: swapped, preset: .hajimete).passed)
    var reversed = JudgeTests.modelLines(data)
    reversed[0].reverse()
    #expect(!judge.judge(written: reversed, preset: .hajimete).passed)
    let mirrored = JudgeTests.modelLines(data).map { $0.map { Point(1000 - $0.x, $0.y) } }
    #expect(!judge.judge(written: mirrored, preset: .hajimete).passed)
  }
}
