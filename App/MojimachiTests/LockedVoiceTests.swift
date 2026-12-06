import Foundation
import Testing

@testable import Mojimachi

/// 鍵の声は、字でも ことばでも、1日に1回まで（D223・D228）。
@Suite("鍵の声")
struct LockedVoiceTests {
  private let calendar = Calendar(identifier: .gregorian)
  private let morning = Date(timeIntervalSince1970: 1_800_000_000)

  private func makeDefaults() -> UserDefaults {
    UserDefaults(suiteName: "LockedVoiceTests-\(UUID().uuidString)")!
  }

  @Test("同じ日の2回目からは言わない。次の日はまた言う", arguments: [false, true])
  func oncePerDay(isWord: Bool) {
    let defaults = makeDefaults()
    #expect(
      LockedVoice.shouldSpeakToday(
        isWord: isWord, now: morning, calendar: calendar, defaults: defaults))
    #expect(
      !LockedVoice.shouldSpeakToday(
        isWord: isWord, now: morning.addingTimeInterval(60), calendar: calendar,
        defaults: defaults))
    #expect(
      LockedVoice.shouldSpeakToday(
        isWord: isWord, now: morning.addingTimeInterval(86_400 * 2), calendar: calendar,
        defaults: defaults))
  }

  @Test("字とことばは、別々に1日1回")
  func lettersAndWordsAreSeparate() {
    let defaults = makeDefaults()
    #expect(
      LockedVoice.shouldSpeakToday(
        isWord: false, now: morning, calendar: calendar, defaults: defaults))
    #expect(
      LockedVoice.shouldSpeakToday(
        isWord: true, now: morning, calendar: calendar, defaults: defaults))
  }
}
