import EntitlementKit
import SoundKit
import SwiftUI

extension Script {
  /// 保護者用の画面のお知らせに出す名前（ふつうの日本語。D157・D160）。
  var wishTitle: String {
    switch self {
    case .hiragana: String(localized: "ひらがな")
    case .katakana: String(localized: "カタカナ")
    case .abc: String(localized: "アルファベットと数字")
    }
  }
}

/// 鍵のカード（§5.3・D3・D80・D160・D220）。鍵のかかった字・ことばを子どもが触ったときに、
/// 共通の重ねる表示（`PopHost`）のまん中のカードとして出す。後ろを押す・下へ払う・「×」で閉じる。
/// 「おとなのひとに おねがいする」は、押した気持ちを記録するだけ。購入画面は開かない。
/// 価格・「かう」ボタン・エラーは出さない（D3・D117）。
/// 「おねがい」を押すと、キャラクターが目をあけて手をふり、ハートが上へ飛び、また ねむる。
struct LockScreenView: View {
  /// 鍵のかかっているもの（購入できる単位）。
  var script: Script
  /// 閉じる（カードを閉じて、元の画面へ戻る）。
  var onClose: () -> Void
  /// おねがいを記録する（既定は本物の記録。試験で差し替える）。
  var onWish: (Script) -> Void = { ProgressStore.shared.makeWish(item: $0.rawValue) }

  /// おねがいを押したあと、起きて手をふっている秒数。
  static let thanksSeconds = UITesting.seconds(1.8, uiTesting: 0.3)
  /// また ねむってから、カードを閉じるまでの秒数。
  static let sleepAgainSeconds = UITesting.seconds(0.7, uiTesting: 0.2)

  static let title = "この もじは まだ ねむっているよ"
  static let voiceLine = VoiceLine.locked.text
  static let thanks = VoiceLine.lockThanks.text
  /// このカードが開いているあいだ、字幕を出さない文（カードに同じ文があるか、後ろで ぼかされるため）。
  static let onScreenLines = [title, thanks, voiceLine]

  @State private var asked = false
  @State private var awake = false
  @State private var closeTask: Task<Void, Never>?

  var body: some View {
    VStack(spacing: 20) {
      Text(asked ? Self.thanks : Self.title)
        .font(.ui(32, bold: true))
        .foregroundStyle(Theme.ink)
        .multilineTextAlignment(.center)
        // 言葉が変わっても、下のキャラクターとボタンが動かないよう、2行ぶんの高さに固定する。
        .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
        .accessibilityIdentifier("lockTitle")
      character
      // 押したあとも場所は空けておく（ボタンの場所を変えない）。
      askButton
        .opacity(asked ? 0 : 1)
        .allowsHitTesting(!asked)
        .accessibilityHidden(asked)
    }
    .frame(maxWidth: .infinity)
    .onAppear {
      SoundPlayer.shared.play(.locked)
      VoicePlayer.shared.speak(.locked)
    }
    .onDisappear { closeTask?.cancel() }
  }

  /// キャラクター。ふだんは ねている絵（zzz も絵に入っている。D164）。おねがいのあと、起きて手をふる。
  private var character: some View {
    MainCharacterArt(
      character: ProgressStore.shared.mainCharacter, size: 260, pose: awake ? .wave : .sleep
    )
    .scaleEffect(awake ? 1.06 : 1)
    .animation(Motion.pop, value: awake)
    .overlay { if awake { RisingHearts() } }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(awake ? "てを ふる キャラクター" : "ねむっている キャラクター")
  }

  private var askButton: some View {
    Button(action: ask) {
      Label("おとなのひとに おねがいする", systemImage: "hands.sparkles.fill")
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

  private func ask() {
    guard !asked else { return }
    withAnimation(Motion.pop) {
      asked = true
      awake = true
    }
    onWish(script)
    VoicePlayer.shared.speak(.lockThanks)
    SoundPlayer.shared.play(.sparkle)
    closeTask = Task {
      try? await Task.sleep(for: .seconds(Self.thanksSeconds))
      guard !Task.isCancelled else { return }
      withAnimation(Motion.gentle) { awake = false }
      try? await Task.sleep(for: .seconds(Self.sleepAgainSeconds))
      guard !Task.isCancelled else { return }
      onClose()
    }
  }
}

/// 上へ ふわっと飛ぶハート（キャラクターの上に重ねる）。「動きを減らす」のときは、ハートを動かさず出すだけ。
private struct RisingHearts: View {
  @State private var rising = false
  private let hearts: [(x: CGFloat, delay: Double, size: CGFloat)] = [
    (-90, 0.0, 40), (-30, 0.25, 52), (40, 0.1, 44), (95, 0.4, 36), (0, 0.55, 48),
  ]

  var body: some View {
    ZStack {
      ForEach(Array(hearts.enumerated()), id: \.offset) { _, heart in
        Image(systemName: "heart.fill")
          .font(.system(size: heart.size))
          .foregroundStyle(Theme.pink)
          .offset(x: heart.x, y: rising ? -170 : 40)
          .opacity(rising ? 0 : 1)
          .animation(
            Motion.reduced ? nil : .easeOut(duration: 1.4).delay(heart.delay), value: rising)
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onAppear { rising = true }
  }
}
