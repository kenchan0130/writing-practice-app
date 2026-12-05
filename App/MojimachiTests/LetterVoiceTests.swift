import Foundation
import Testing

@testable import Mojimachi

/// 字の声は、字が出たときの1回と、スピーカーのボタンだけ（D209）。
@Suite("字の声", .serialized)
@MainActor
struct LetterVoiceTests {
  /// 言った字と、止めた回数を数える。
  final class Log {
    var spoken: [String] = []
    var stops = 0
  }

  private func makeModel(start: Character = "あ") -> (WritingModel, Log) {
    let model = WritingModel(activity: WritingActivity(), start: start)
    let log = Log()
    model.speakLetter = { log.spoken.append($0) }
    model.stopVoice = { log.stops += 1 }
    return (model, log)
  }

  @Test("モデルを作っただけでは言わない（画面が作り直されても鳴らない）")
  func creatingDoesNotSpeak() {
    let model = WritingModel(activity: WritingActivity(), start: "あ")
    let log = Log()
    model.speakLetter = { log.spoken.append($0) }
    #expect(log.spoken.isEmpty)
  }

  @Test("画面に入ったとき1回だけ言う。ボタンでもう一度言う")
  func announcesOnEntryAndButton() {
    let (model, log) = makeModel()
    model.announceLetter()
    #expect(log.spoken == ["あ"])
    model.announceLetter()
    #expect(log.spoken == ["あ", "あ"])
  }

  @Test("やりなおしやステップが進んでも、字は言わない")
  func retryDoesNotSpeak() {
    let (model, log) = makeModel()
    model.announceLetter()
    model.retryStep()
    model.restartCharacter()
    model.simulateModelWriting(until: .jibunde)
    #expect(log.spoken == ["あ"])
  }

  @Test("字を変えたら、前の声を止めて、新しい字を1回だけ言う（あ が残らない）")
  func switchingStopsOldVoice() {
    let (model, log) = makeModel()
    model.announceLetter()
    model.nextCharacter()
    #expect(log.stops == 1)
    #expect(log.spoken == ["あ", "い"])
    model.previousCharacter()
    model.jump(to: "う")
    #expect(log.stops == 3)
    #expect(log.spoken == ["あ", "い", "あ", "う"])
    // 同じ字へ移っても言い直さない。
    model.jump(to: "う")
    #expect(log.spoken.count == 4)
  }

  @Test("字を変えたら、前の字の「みる」の予定が残らない")
  func switchingCancelsScheduledWork() async throws {
    let (model, log) = makeModel()
    model.announceLetter()
    model.nextCharacter()
    model.stopAll()
    try await Task.sleep(for: .seconds(0.2))
    #expect(log.spoken == ["あ", "い"])
    #expect(model.character?.char == "い")
  }
}
