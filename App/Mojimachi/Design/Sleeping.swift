import SwiftUI

/// 鍵のかかった ことば・字の見た目（D220・D222）。絵は うすい色のまま見せ、小さな鍵の印を付ける
/// （買うと見られることが分かるよう、鍵にする。D222 で「zzz」から変えた）。どの画面もこれにそろえる。
extension View {
  /// 鍵のかかったものの絵（色を うすく、やわらかく）。
  func sleepingPicture() -> some View {
    saturation(0.45).opacity(0.62)
  }
}

/// 小さな鍵の印（白い まるに、金色の鍵。押せる物ではないので、飾り）。
struct LockMark: View {
  var size: CGFloat = 30

  var body: some View {
    Image(systemName: "lock.fill")
      .font(.system(size: size * 0.62, weight: .bold))
      .foregroundStyle(Color(red: 0.93, green: 0.66, blue: 0.13))
      .frame(width: size * 1.3, height: size * 1.3)
      .background(Circle().fill(.white))
      .overlay(Circle().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 1.5))
      .accessibilityHidden(true)
  }
}
