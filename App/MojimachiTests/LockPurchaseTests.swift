import EntitlementKit
import Foundation
import Testing

@testable import Mojimachi

/// 鍵のカードに価格は出ない。出す文は、字と ことばで決まっている（D3・D228）。
@Suite("鍵のカード")
struct LockPurchaseTests {
  @Test("字幕を出さない文は、カードに出る文と声の文だけ。「おねがい」の文は無い")
  func onScreenLines() {
    let letter = LockScreenView.onScreenLines(for: .letter(.katakana))
    let word = LockScreenView.onScreenLines(for: .word(.hiraganaWords))
    #expect(letter == [LockScreenView.title, LockScreenView.voiceLine])
    #expect(word == [LockScreenView.wordTitle, LockScreenView.wordVoiceLine])
    for line in letter + word {
      #expect(!line.contains("円") && !line.contains("¥") && !line.contains("かう"))
      #expect(!line.contains("できたよ") && !line.contains("したよ"))
    }
  }

  @Test("保護者用の画面に出す名前")
  func titles() {
    #expect(LockTarget.script(.katakana).wishTitle == "カタカナ")
    #expect(LockTarget.script(.abc).wishTitle == "アルファベットと数字")
    #expect(LockTarget.hiraganaWords.wishTitle == "ひらがなの ことば")
  }
}
