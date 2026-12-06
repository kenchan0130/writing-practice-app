import ContentModel
import Foundation
import Testing

@testable import JudgeKit

/// ひらがなのパックのデータを使って、判定の基本の動きを確かめる（D107・D145）。
@Suite("判定")
struct JudgeTests {
  static let packDirectory = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()  // JudgeKitTests
    .deletingLastPathComponent()  // Tests
    .deletingLastPathComponent()  // Packages
    .deletingLastPathComponent()  // リポジトリ
    .appendingPathComponent("Content/Packs/hira")

  static func character(_ char: Character) throws -> CharacterData {
    let code = String(char.unicodeScalars.first!.value, radix: 16)
    let url = packDirectory.appendingPathComponent("hira.\(code).json")
    return try JSONDecoder().decode(CharacterData.self, from: Data(contentsOf: url))
  }

  /// お手本の線そのもの（子どもが完璧に書いた場合）。
  static func modelLines(_ data: CharacterData) -> [Polyline] {
    data.strokes.map { Geometry.polyline(of: $0) }
  }

  /// 決まった揺れを足す（手書きのぶれの代わり）。
  static func jittered(_ lines: [Polyline], amplitude: Double) -> [Polyline] {
    lines.enumerated().map { s, line in
      line.enumerated().map { i, p in
        Point(
          p.x + amplitude * sin(Double(i) * 0.9 + Double(s)),
          p.y + amplitude * cos(Double(i) * 1.3 + Double(s)))
      }
    }
  }

  @Test("お手本どおりに書けば、どの設定でも合格ではなまる", arguments: Array("きたほくそる"))
  func perfectWriting(char: Character) throws {
    let data = try Self.character(char)
    let judge = Judge(character: data)
    for preset in JudgePreset.allCases {
      let result = judge.judge(written: Self.modelLines(data), preset: preset)
      #expect(result.passed, "\(char) \(preset): \(result.issues)")
      #expect(result.rating == .hanamaru, "\(char) \(preset)")
    }
  }

  @Test("小さく、ずれた場所に書いても合格（字全体の位置と大きさを合わせる）")
  func scaledAndShifted() throws {
    let data = try Self.character("き")
    let lines = Self.modelLines(data).map { line in
      line.map { Point($0.x * 0.5 + 300, $0.y * 0.5 + 200) }
    }
    #expect(Judge(character: data).judge(written: lines, preset: .shikkari).passed)
  }

  @Test("少しぶれた線は合格")
  func smallJitter() throws {
    let data = try Self.character("た")
    let lines = Self.jittered(Self.modelLines(data), amplitude: 25)
    let result = Judge(character: data).judge(written: lines, preset: .naretekita)
    #expect(result.passed, "\(result.issues)")
  }

  @Test("大きくゆがんだ画は形で不合格")
  func distortedStroke() throws {
    let data = try Self.character("た")
    var lines = Self.modelLines(data)
    lines[0] = lines[0].enumerated().map { i, p in Point(p.x, p.y + Double(i) * 12) }
    let result = Judge(character: data).judge(written: lines, preset: .shikkari)
    #expect(!result.passed)
    #expect(result.issues.contains { if case .shape(model: 0, _) = $0 { true } else { false } })
  }

  @Test("丸みを直線でつぶした「そ」は、なれてきた 以上で不合格（最初の試作で見つけた甘さ）")
  func coarseSo() throws {
    let data = try Self.character("そ")
    let lines = Self.modelLines(data).map { line in
      line.enumerated().filter { $0.offset % 16 == 0 || $0.offset == line.count - 1 }.map(\.element)
    }
    let judge = Judge(character: data)
    for preset in [JudgePreset.naretekita, .shikkari, .kicchiri] {
      #expect(!judge.judge(written: lines, preset: preset).passed, "\(preset)")
    }
  }

  @Test("長い画を途中で止めると、はじめて でも不合格")
  func truncatedStroke() throws {
    let data = try Self.character("つ")
    let lines = Self.modelLines(data).map { Array($0.prefix($0.count / 2)) }
    let result = Judge(character: data).judge(written: lines, preset: .hajimete)
    #expect(!result.passed)
  }

  @Test("1画を2本に分けて書いた線: はじめて・なれてきた は合格、しっかり・きっちり は画数ちがい（D77・D84）")
  func splitStroke() throws {
    let data = try Self.character("つ")
    let line = Self.modelLines(data)[0]
    let half = line.count / 2
    let lines = [Array(line[...half]), Array(line[(half + 1)...])]
    let judge = Judge(character: data)
    let easy = judge.judge(written: lines, preset: .naretekita)
    #expect(easy.passed, "\(easy.issues)")
    #expect(easy.splitOrJoined)
    let strict = judge.judge(written: lines, preset: .shikkari)
    #expect(!strict.passed)
    #expect(strict.issues.first == .strokeCount(expected: 1, actual: 2))
  }

  @Test("2画をつなげて書いた線も、はじめて では合格（D77）")
  func joinedStrokes() throws {
    let data = try Self.character("り")
    let lines = Self.modelLines(data)
    let joined = [lines[0] + lines[1]]
    let result = Judge(character: data).judge(written: joined, preset: .hajimete)
    #expect(result.passed, "\(result.issues)")
    #expect(result.splitOrJoined)
  }

  @Test("書き終わりの合図: 画数どおりなら1秒後に判定、足りなければ3秒後に光らせる（D77）")
  func endSignalByCount() throws {
    let data = try Self.character("き")
    let lines = Self.modelLines(data)
    let judge = Judge(character: data)
    #expect(judge.endSignal(for: lines) == .judgeAfterPause)
    #expect(judge.endSignal(for: Array(lines.prefix(2))) == .highlightAfterPause)
    #expect(judge.endSignal(for: []) == .highlightAfterPause)
  }

  @Test("書き終わりの合図: 分けた線・つなげた線も、当てはまれば判定に進む（D77）")
  func endSignalSplitAndJoin() throws {
    let tsu = try Self.character("つ")
    let line = Self.modelLines(tsu)[0]
    let half = line.count / 2
    let split = [Array(line[...half]), Array(line[(half + 1)...])]
    #expect(Judge(character: tsu).endSignal(for: split) == .judgeAfterPause)
    let ri = try Self.character("り")
    let lines = Self.modelLines(ri)
    #expect(Judge(character: ri).endSignal(for: [lines[0] + lines[1]]) == .judgeAfterPause)
  }

  @Test("書き終わりの合図: お手本より3画以上多ければ、すぐ光らせる（D77）")
  func endSignalTooMany() throws {
    let data = try Self.character("く")
    let scribble: Polyline = [Point(100, 100), Point(200, 200)]
    let written = Self.modelLines(data) + [scribble, scribble, scribble]
    #expect(Judge(character: data).endSignal(for: written) == .highlightNow)
  }

  @Test("分けても形がちがう線は、画数ちがいのまま不合格")
  func splitButWrong() throws {
    let data = try Self.character("つ")
    let lines = [[Point(100, 100), Point(200, 100)], [Point(800, 800), Point(900, 900)]]
    let result = Judge(character: data).judge(written: lines, preset: .hajimete)
    #expect(!result.passed)
  }

  @Test("書き順をまちがえると不合格")
  func wrongOrder() throws {
    let data = try Self.character("き")
    var lines = Self.modelLines(data)
    lines.swapAt(0, 1)
    let result = Judge(character: data).judge(written: lines, preset: .hajimete)
    #expect(!result.passed)
    #expect(result.issues.contains(.order(written: 0, model: 1)))
  }

  @Test("画を逆向きに書くと不合格")
  func reversedStroke() throws {
    let data = try Self.character("き")
    var lines = Self.modelLines(data)
    lines[2] = lines[2].reversed()
    let result = Judge(character: data).judge(written: lines, preset: .hajimete)
    #expect(!result.passed)
    #expect(result.issues.contains(.direction(model: 2)))
  }

  @Test("鏡に映した字は不合格")
  func mirroredCharacter() throws {
    let data = try Self.character("く")
    let lines = Geometry.mirrored(Self.modelLines(data))
    let result = Judge(character: data).judge(written: lines, preset: .hajimete)
    #expect(!result.passed)
    #expect(result.issues.contains(.mirrored))
  }

  @Test("画の数が違うと不合格")
  func wrongStrokeCount() throws {
    let data = try Self.character("き")
    let lines = Array(Self.modelLines(data).prefix(3))
    let result = Judge(character: data).judge(written: lines, preset: .hajimete)
    #expect(!result.passed)
    #expect(result.issues.contains(.strokeCount(expected: 4, actual: 3)))
  }

  @Test("設定で書き順を見ないときは、書き順がちがっても合格")
  func orderNotChecked() throws {
    let data = try Self.character("き")
    var lines = Self.modelLines(data).map { Geometry.resample($0) }
    lines.swapAt(0, 1)
    let config = JudgeConfig(shapeTolerance: 150, checksOrder: false)
    let result = Judge(character: data).evaluate(lines, config: config)
    #expect(result.passed, "\(result.issues)")
  }
}

@Suite("まちがいの見せ方（D195）")
struct JudgeFeedbackTests {
  private func feedback(_ char: Character, _ lines: [Polyline]) throws -> JudgeFeedback? {
    let data = try JudgeTests.character(char)
    let result = Judge(character: data).judge(written: lines, preset: .hajimete)
    return JudgeFeedback(
      result: result, writtenCount: lines.count, modelCount: data.strokes.count)
  }

  @Test("合格のときは出さない")
  func passed() throws {
    let data = try JudgeTests.character("き")
    #expect(try feedback("き", JudgeTests.modelLines(data)) == nil)
  }

  @Test("書き順がちがう: 最初にちがう画に色をつけ、そこで書くはずの画を見せる")
  func order() throws {
    let data = try JudgeTests.character("き")
    var lines = JudgeTests.modelLines(data)
    lines.swapAt(0, 1)
    #expect(
      try feedback("き", lines) == JudgeFeedback(kind: .order, writtenStroke: 0, modelStroke: 0))
  }

  @Test("向きがぎゃく: ぎゃくに書いた画に色をつけ、正しい向きを見せる")
  func direction() throws {
    let data = try JudgeTests.character("き")
    var lines = JudgeTests.modelLines(data)
    lines[2] = lines[2].reversed()
    #expect(
      try feedback("き", lines) == JudgeFeedback(kind: .direction, writtenStroke: 2, modelStroke: 2))
  }

  @Test("形がちがう")
  func shape() throws {
    let data = try JudgeTests.character("た")
    var lines = JudgeTests.modelLines(data)
    lines[0] = lines[0].enumerated().map { i, p in Point(p.x, p.y + Double(i) * 12) }
    let result = Judge(character: data).judge(written: lines, preset: .shikkari)
    let f = JudgeFeedback(result: result, writtenCount: lines.count, modelCount: data.strokes.count)
    #expect(f?.kind == .shape)
    #expect(f?.writtenStroke == 0)
    #expect(f?.modelStroke == 0)
  }

  private func failed(_ issues: [JudgeIssue]) -> JudgeFeedback? {
    let result = JudgeResult(
      passed: false, rating: nil, issues: issues, shapeDistances: [], assignment: [0, 1, 2])
    return JudgeFeedback(result: result, writtenCount: 3, modelCount: 3)
  }

  @Test("ほめ言葉は事実に合うときだけ（D232）")
  func praiseMatchesFacts() {
    // 形だけずれた: 「じゅんばん あってるよ」と言える。
    #expect(failed([.shape(model: 1, distance: 40)])?.praiseFits == true)
    // 形のずれと書き順のちがい: 書き順は合っていないので、ほめない。
    #expect(
      failed([.order(written: 0, model: 1), .shape(model: 1, distance: 40)])?.praiseFits == false)
    #expect(failed([.shape(model: 2, distance: 40), .direction(model: 1)])?.praiseFits == false)
    // 書き順だけ・向きだけ: 「かたちは いいね」と言える。
    #expect(failed([.order(written: 0, model: 1)])?.praiseFits == true)
    #expect(failed([.direction(model: 1)])?.praiseFits == true)
    // 書き順と、別の画のずれ: 形は合っていないので、ほめない。
    #expect(
      failed([.order(written: 0, model: 0), .deviation(model: 2, distance: 90)])?.praiseFits
        == false)
    #expect(failed([.direction(model: 0), .shape(model: 1, distance: 40)])?.praiseFits == false)
  }

  @Test("画が足りない: 次に書く画を見せる")
  func missing() throws {
    let data = try JudgeTests.character("き")
    let lines = Array(JudgeTests.modelLines(data).prefix(3))
    #expect(
      try feedback("き", lines)
        == JudgeFeedback(kind: .missingStroke, writtenStroke: nil, modelStroke: 3))
  }

  @Test("画が多い: 多い画に色をつける")
  func extra() throws {
    let data = try JudgeTests.character("き")
    let lines = JudgeTests.modelLines(data) + [[Point(100, 100), Point(300, 120)]]
    #expect(
      try feedback("き", lines)
        == JudgeFeedback(kind: .extraStroke, writtenStroke: 4, modelStroke: nil))
  }

  @Test("鏡の字")
  func mirrored() throws {
    let data = try JudgeTests.character("く")
    let lines = Geometry.mirrored(JudgeTests.modelLines(data))
    #expect(try feedback("く", lines)?.kind == .mirrored)
  }
}

@Suite("線の置き直し")
struct GeometryTests {
  @Test("長さにそって同じ間かくの点に置き直す")
  func resample() {
    let line: Polyline = [Point(0, 0), Point(100, 0), Point(100, 100)]
    let points = Geometry.resample(line, count: 5)
    #expect(points.count == 5)
    #expect(points.first == Point(0, 0))
    #expect(points.last == Point(100, 100))
    #expect(abs(points[2].x - 100) < 1e-9 && abs(points[2].y) < 1e-9)
  }

  @Test("点が1つの線は、その点を並べる")
  func resampleSinglePoint() {
    #expect(Geometry.resample([Point(5, 5)], count: 3) == [Point(5, 5), Point(5, 5), Point(5, 5)])
  }
}
