import SwiftUI

/// 「ねむっている」見た目（D220）。鍵のかかったことば・字は、灰色の影絵や鍵ではなく、
/// 絵を うすい色のまま見せて、小さな「zzz」の印を付ける。どの画面もこれにそろえる。
extension View {
  /// ねむっているものの絵（色を うすく、やわらかく）。
  func sleepingPicture() -> some View {
    saturation(0.45).opacity(0.62)
  }
}

/// 小さな「zzz」の印（ねむっている印。押せる物ではないので、数 pt の飾り）。
struct SleepingMark: View {
  var size: CGFloat = 30

  var body: some View {
    Image(systemName: "moon.zzz.fill")
      .font(.system(size: size, weight: .bold))
      .symbolRenderingMode(.palette)
      .foregroundStyle(Theme.blue, Theme.inkSoft)
      .accessibilityHidden(true)
  }
}
