import SwiftUI

/// 子どもの画面の、縦のスクロールバー（D216・D222）。標準の細い灰色のバーのかわりに、
/// うすい道の上を、白いふちの太い だいだい色の玉が すべる。続きがあることを いつも見せ、
/// 動かしているあいだは はっきり出す。中身が画面に収まるときは出さない。押せない（見るだけ）。
struct ChildScrollBar: ViewModifier {
  private struct Metrics: Equatable {
    var offset: CGFloat = 0
    var content: CGFloat = 0
    var visible: CGFloat = 0
  }

  /// バーの太さ。
  static let width: CGFloat = 14
  /// 上の あき（上に見出しが重なる画面は、その下から）。
  var top: CGFloat = 16
  /// 下の あき。
  var bottom: CGFloat = 16

  @State private var metrics = Metrics()
  @State private var scrolling = false

  func body(content: Content) -> some View {
    content
      .scrollIndicators(.hidden)
      .onScrollGeometryChange(for: Metrics.self) {
        Metrics(
          offset: $0.contentOffset.y + $0.contentInsets.top, content: $0.contentSize.height,
          visible: $0.containerSize.height)
      } action: { _, value in
        metrics = value
      }
      .onScrollPhaseChange { _, phase in
        withAnimation(Motion.gentle) { scrolling = phase != .idle }
      }
      .overlay(alignment: .topTrailing) { bar }
  }

  @ViewBuilder private var bar: some View {
    let track = metrics.visible - top - bottom
    if metrics.content > metrics.visible + 1, track > 60 {
      let thumb = max(64, track * metrics.visible / metrics.content)
      let progress = min(max(metrics.offset / (metrics.content - metrics.visible), 0), 1)
      ZStack(alignment: .top) {
        Capsule()
          .fill(Theme.ink.opacity(0.1))
        Capsule()
          .fill(Theme.accent)
          .overlay(Capsule().stroke(.white, lineWidth: 3))
          .frame(height: thumb)
          .shadow(color: Theme.ink.opacity(0.15), radius: 3, y: 2)
          .offset(y: (track - thumb) * progress)
      }
      .frame(width: Self.width, height: track)
      .opacity(scrolling ? 1 : 0.6)
      .scaleEffect(x: scrolling ? 1.15 : 1, anchor: .trailing)
      .padding(.top, top)
      .padding(.trailing, 8)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }
}

extension View {
  /// 子どもの画面の縦のスクロールに付ける（`ScrollView` に直接付ける）。
  func childScrollBar(top: CGFloat = 16, bottom: CGFloat = 16) -> some View {
    modifier(ChildScrollBar(top: top, bottom: bottom))
  }
}
