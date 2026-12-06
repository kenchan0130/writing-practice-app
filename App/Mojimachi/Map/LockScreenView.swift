import EntitlementKit
import SoundKit
import SwiftUI

extension Script {
  /// 保護者用の画面の購入に出す名前（ふつうの日本語。D157・D228）。
  var lockTitle: String {
    switch self {
    case .hiragana: String(localized: "ひらがな")
    case .katakana: String(localized: "カタカナ")
    case .abc: String(localized: "アルファベットと数字")
    }
  }
}

extension LockTarget {
  /// 保護者用の画面の購入に出す名前（D223・D228）。
  var wishTitle: String {
    switch self {
    case .script(let script): script.lockTitle
    case .hiraganaWords: String(localized: "ひらがなの ことば")
    }
  }
}

/// 鍵のカードを出す求め（D223）。何が ねむっているか（`target`）と、字の鍵か ことばの鍵か（`isWord`）。
/// 字の鍵は「この もじは…」、ことばの鍵は「この ことばは…」と言う。
struct LockRequest: Equatable {
  var target: LockTarget
  var isWord: Bool

  static func letter(_ script: Script) -> LockRequest {
    .init(target: .script(script), isWord: false)
  }
  static func word(_ target: LockTarget) -> LockRequest { .init(target: target, isWord: true) }
}

/// 鍵のカード（§5.3・D3・D80・D160・D220・D228）。鍵のかかった字・ことばを子どもが触ったときに、
/// 共通の重ねる表示（`PopHost`）のまん中のカードとして出す。後ろを押す・下へ払う・「×」で閉じる。
/// 「おとなのひとへ」を押すと、カードを閉じて、保護者用の確認（九九）を出す。購入は、その確認の先だけ。
/// 価格・「かう」ボタン・エラーは出さない（D3・D117）。
struct LockScreenView: View {
  /// 鍵のかかっているもの（購入できる単位）と、字かことばか。
  var request: LockRequest
  /// 「おとなのひとへ」を押した。カードを閉じて、保護者用の確認へ進む（D228）。
  var onAskAdult: (LockTarget) -> Void

  static let title = "この もじは まだ ねむっているよ"
  static let wordTitle = "この ことばは まだ ねむっているよ"
  static let voiceLine = VoiceLine.locked.text
  static let wordVoiceLine = VoiceLine.lockedWord.text
  /// このカードが開いているあいだ、字幕を出さない文（カードに同じ文があるか、後ろで ぼかされるため）。
  static func onScreenLines(for request: LockRequest) -> [String] {
    request.isWord ? [wordTitle, wordVoiceLine] : [title, voiceLine]
  }

  private var shownTitle: String { request.isWord ? Self.wordTitle : Self.title }

  var body: some View {
    VStack(spacing: 20) {
      Text(shownTitle)
        .font(.ui(32, bold: true))
        .foregroundStyle(Theme.ink)
        .multilineTextAlignment(.center)
        // 言葉が変わっても、下のキャラクターとボタンが動かないよう、2行ぶんの高さに固定する。
        .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
        .accessibilityIdentifier("lockTitle")
      character
      adultButton
    }
    .frame(maxWidth: .infinity)
    .onAppear {
      SoundPlayer.shared.play(.locked)
      // 声は、字でも ことばでも、1日に1回まで。あとは、声なしでカードだけ見せる（D223・D228）。
      // おとなしモードや声の音量 0 のときは、鳴らないので、言ったことにしない。
      let store = ProgressStore.shared
      if !store.quietMode, store.voiceVolume > 0,
        LockedVoice.shouldSpeakToday(isWord: request.isWord)
      {
        VoicePlayer.shared.speak(request.isWord ? .lockedWord : .locked)
      }
    }
  }

  /// ねている キャラクター（zzz も絵に入っている。D164）。
  private var character: some View {
    MainCharacterArt(
      character: ProgressStore.shared.mainCharacter, size: 260, pose: .sleep
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("ねむっている キャラクター")
  }

  /// 保護者用の確認へ進むボタン（高さ 120pt。価格・「かう」は出さない）。
  private var adultButton: some View {
    Button { onAskAdult(request.target) } label: {
      Label("おとなのひとへ", systemImage: "figure.2.and.child.holdinghands")
        .font(.ui(28, bold: true))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 36)
        .frame(minWidth: 104, minHeight: 120)
        .background(Theme.accent, in: .rect(cornerRadius: Theme.Radius.large))
        .softShadow()
    }
    .buttonStyle(.childPress)
    .accessibilityIdentifier("lockAsk")
  }
}

/// 鍵の声（「おとなのひとに おねがいしてね」）は、字でも ことばでも、1日に1回まで（D223・D228）。
/// 何日の分まで言ったかを、この端末の `UserDefaults` に置く。字とことばは、別々に数える。
enum LockedVoice {
  static func key(isWord: Bool) -> String { isWord ? "lockedWordVoiceDay" : "lockedLetterVoiceDay" }

  /// 今日まだ言っていなければ true にして、今日言ったことにする。
  static func shouldSpeakToday(
    isWord: Bool, now: Date = Date(), calendar: Calendar = .current,
    defaults: UserDefaults = .standard
  ) -> Bool {
    let key = key(isWord: isWord)
    if let last = defaults.object(forKey: key) as? Date, calendar.isDate(last, inSameDayAs: now) {
      return false
    }
    defaults.set(now, forKey: key)
    return true
  }
}
