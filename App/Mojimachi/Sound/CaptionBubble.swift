import SwiftUI

/// 字幕の吹き出し（§3.9・D216）。声を読んでいるあいだ、画面の上に出す。
/// キャラクターの吹き出しと同じ形・同じ書体。次の決まりで出す。
/// - 画面にすでに同じ文があるときは出さない（`onScreen`）。
/// - 幅は画面の 60% まで。左上の「←」には かからない。
/// - キャラクターがいて、その吹き出しに字幕を入れる画面では、ここには出さない（`inCharacter`）。
/// - タブの上には出さない。タブの段がある画面は、`top` を段の下にする。
struct CaptionBubble: View {
  /// 画面に出ている文。字幕がこれと同じなら出さない。
  var onScreen: [String] = []
  /// キャラクターの吹き出しに字幕を入れている（ここには出さない）。
  var inCharacter = false
  /// 画面の上からの間。「←」やタブの段があるときは、その下にする。
  var top: CGFloat = 12

  /// 字幕の幅の上限（画面の幅に対する割合）。
  static let widthRatio: CGFloat = 0.6

  var body: some View {
    let caption = VoicePlayer.shared.caption
    GeometryReader { proxy in
      VStack {
        if let text = caption, !inCharacter, !onScreen.contains(text) {
          SpeechBubble(text, size: 34)
            .frame(maxWidth: proxy.size.width * Self.widthRatio)
            .padding(.top, top)
            .transition(.scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
        }
        Spacer(minLength: 0)
      }
      .frame(maxWidth: .infinity)
    }
    .animation(Motion.pop, value: caption)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
