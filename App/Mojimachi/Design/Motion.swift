import SwiftUI
import UIKit

/// 動きの決まり（D216）。ばねの強さと長さをここで決める。「動きを減らす」がオンのときは、
/// どれも短い、ふわっと変わるだけの動きになる（その分け方もここだけ）。
@MainActor
enum Motion {
  /// 「動きを減らす」がオンか。
  static var reduced: Bool { UIAccessibility.isReduceMotionEnabled }

  /// ボタンを押した・離した（ぷにっと沈んで、はずんで戻る）。
  static var press: Animation {
    reduced ? .easeOut(duration: 0.1) : .spring(duration: 0.3, bounce: 0.35)
  }

  /// ぽんと出る・ふくらむ（吹き出し・ステッカー・ごほうび）。
  static var pop: Animation {
    reduced ? .easeOut(duration: 0.15) : .spring(duration: 0.45, bounce: 0.4)
  }

  /// 画面の入れ替え（進む・戻る）。
  static var screen: Animation {
    reduced ? .easeInOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.08)
  }

  /// ゆったりした動き（重ねる表示・つまみの板のすべり）。
  static var gentle: Animation {
    reduced ? .easeInOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.2)
  }

  /// 消えるときの短いフェード。
  static var fade: Animation { .easeOut(duration: 0.18) }

  /// 重ねる表示（箱・鍵・ダイアログ）の出入り。出るときは少し広がり、消えるときは短く消える。
  static var overlayTransition: AnyTransition {
    reduced
      ? .opacity
      : .asymmetric(
        insertion: .scale(scale: 0.9).combined(with: .opacity),
        removal: .opacity.animation(fade))
  }

  /// 画面の入れ替えの向き。`ContentView` が、画面を変える前に決める。
  @MainActor
  final class Navigation {
    /// 進む（次の画面は右から）か、戻る（左から）か。
    var forward = true
  }

  /// 画面の入れ替えの動き。進むときは右から、戻るときは左から押し出すように入れ替わり、少しだけ縮む。
  /// 「動きを減らす」のときは、ふわっと変わるだけ。
  static func screenTransition(_ navigation: Navigation) -> AnyTransition {
    reduced ? .opacity : AnyTransition(ScreenPush(navigation: navigation))
  }
}

/// 押し出すような画面の入れ替え。向きは、動くときにそのつど読む（消える側の向きも合う）。
private struct ScreenPush: Transition {
  var navigation: Motion.Navigation

  func body(content: Content, phase: TransitionPhase) -> some View {
    let forward = navigation.forward
    let away: CGFloat = phase == .willAppear ? (forward ? 1 : -1) : (forward ? -1 : 1)
    content
      .visualEffect { view, proxy in
        view
          .offset(x: phase.isIdentity ? 0 : proxy.size.width * 0.3 * away)
          .scaleEffect(phase.isIdentity ? 1 : 0.96)
      }
      .opacity(phase.isIdentity ? 1 : 0)
  }
}
