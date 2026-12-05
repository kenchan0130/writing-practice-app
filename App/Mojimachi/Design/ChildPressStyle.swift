import SwiftUI

private struct ChildPressedKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// 子どもの押すボタンを、いま押しているか。影が浅くなる（`softShadow()` が読む）。
  var isChildPressed: Bool {
    get { self[ChildPressedKey.self] }
    set { self[ChildPressedKey.self] = newValue }
  }
}

/// 押したときの手ざわりを1か所にまとめたもの（D216）。ぷにっと 0.94 倍に沈み、影が浅くなり、
/// 離すとはずんで戻る。押した瞬間に、タップの音を1回だけ鳴らす。
/// 触覚（`.sensoryFeedback`）は、iPad には振動の部品がないので付けない。
private struct ChildPress: ViewModifier {
  var isPressed: Bool
  var scale: CGFloat

  func body(content: Content) -> some View {
    content
      .environment(\.isChildPressed, isPressed)
      .scaleEffect(isPressed ? scale : 1)
      .animation(Motion.press, value: isPressed)
      .onChange(of: isPressed) { _, pressed in
        if pressed { SoundPlayer.shared.play(.tap) }
      }
  }
}

extension View {
  /// 子どもの押すボタンの手ざわり（沈み・影・ばね・音）。`ButtonStyle` の中で使う。
  func childPress(_ isPressed: Bool, scale: CGFloat = 0.94) -> some View {
    modifier(ChildPress(isPressed: isPressed, scale: scale))
  }
}

/// 子どもの画面のボタンは、すべてこれを通す（D216）。`.plain` は使わない。
/// 音もここで鳴るので、ボタンの中でタップの音を鳴らさない（二重になる）。
struct ChildPressStyle: ButtonStyle {
  var scale: CGFloat = 0.94

  func makeBody(configuration: Configuration) -> some View {
    configuration.label.childPress(configuration.isPressed, scale: scale)
  }
}

extension ButtonStyle where Self == ChildPressStyle {
  static var childPress: ChildPressStyle { ChildPressStyle() }
}
