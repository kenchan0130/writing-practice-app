import Foundation
import Testing

@testable import Mojimachi

/// ことばの鍵の声は、1日に1回まで（D223）。
@Suite("ことばの鍵の声")
struct LockedWordVoiceTests {
  @Test("同じ日の2回目からは言わない。次の日はまた言う")
  func oncePerDay() {
    let defaults = UserDefaults(suiteName: "LockedWordVoiceTests-\(UUID().uuidString)")!
    let calendar = Calendar(identifier: .gregorian)
    let morning = Date(timeIntervalSince1970: 1_800_000_000)
    #expect(LockedWordVoice.shouldSpeakToday(now: morning, calendar: calendar, defaults: defaults))
    #expect(
      !LockedWordVoice.shouldSpeakToday(
        now: morning.addingTimeInterval(60), calendar: calendar, defaults: defaults))
    #expect(
      LockedWordVoice.shouldSpeakToday(
        now: morning.addingTimeInterval(86_400 * 2), calendar: calendar, defaults: defaults))
  }
}
