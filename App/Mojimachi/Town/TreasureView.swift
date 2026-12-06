import SwiftUI

/// たからもの（まち・いえ。D212・D213・D219）。まちと いえは、2つとも持ったまま、タブで横にすべらせて切り替える
/// （切り替えのたびに絵を作り直さない）。絵は画面いっぱいで、タブは絵の上に、真ん中に浮かぶ。
/// 「←」は ContentView が左上に重ねる。
struct TreasureView: View {
  var tab: TreasureTabs.Tab
  /// ステッカーの入れ物を開いて、まちを始める（おたのしみ ボックスの「まちに はる」から）。
  var startsWithStickers: Bool
  var onSelect: (TreasureTabs.Tab) -> Void
  /// いえの たんす（クローゼット）を押した。
  var onCloset: () -> Void
  /// 何もない まちの案内から「ことば」へ。
  var onKotoba: () -> Void

  var body: some View {
    GeometryReader { proxy in
      let width = proxy.size.width
      HStack(spacing: 0) {
        TownView(
          startsWithStickers: startsWithStickers, onKotoba: onKotoba, isActive: tab == .town
        )
        .frame(width: width)
        // 見えていない方は、VoiceOver からも かくす。
        .accessibilityHidden(tab != .town)
        HouseView(onCloset: onCloset, isActive: tab == .house)
          .frame(width: width)
          .accessibilityHidden(tab != .house)
      }
      .frame(width: width * 2, alignment: .leading)
      .offset(x: tab == .house ? -width : 0)
      .frame(width: width, alignment: .leading)
      .clipped()
      .animation(Motion.screen, value: tab)
    }
    .ignoresSafeArea()
    // 「←」（104pt）と同じ高さの中心に、タブを置く。
    .overlay(alignment: .top) {
      TreasureTabs(selection: tab, onSelect: onSelect)
        .padding(.top, 6)
    }
  }
}
