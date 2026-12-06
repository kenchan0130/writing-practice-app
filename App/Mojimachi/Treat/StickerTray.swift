import RecordKit
import SwiftUI

/// 引っぱっているステッカー（指の場所は、`StickerTray.space` の座標）。
struct StickerDrag: Equatable {
  var sticker: OwnedSticker
  var location: CGPoint
}

/// ステッカーの入れ物（§3.3・D54・D219）。まだ貼っていないステッカーが、横に並ぶ（多いときは横にすべらせる）。
/// 引っぱって貼る。押すだけでも貼れる（引っぱるのが むずかしい子のため）。
/// 貼る先は、まちか ずかんの表紙。どこに貼るかは、呼ぶ側が `onDrop` で決める。
/// 出入りは、下からすべる（呼ぶ側が `.transition(.stickerTray)` を付けて、`Motion.gentle` で動かす）。
/// 子どもの画面なので、数字・エラー・価格は出さない（D3・D117）。
struct StickerTray: View {
  /// 指の場所を はかる座標の名前。貼る先を含む いちばん外の View に付ける。
  static let space = "stickerBoard"

  /// まだ貼っていないステッカー。
  var stickers: [OwnedSticker]
  /// この場所に貼ってあるステッカーがあるか（はがし方の案内を出す）。
  var hasPlaced: Bool
  /// ステッカーを1枚でも持っているか（ほかの場所に貼ってある分もふくむ）。nil なら、貼ってあるかだけで決める。
  var ownsAny: Bool?
  @Binding var drag: StickerDrag?
  var onTap: (OwnedSticker) -> Void
  var onDrop: (OwnedSticker, CGPoint) -> Void
  var onClose: () -> Void

  init(
    stickers: [OwnedSticker], hasPlaced: Bool, ownsAny: Bool? = nil,
    drag: Binding<StickerDrag?>, onTap: @escaping (OwnedSticker) -> Void,
    onDrop: @escaping (OwnedSticker, CGPoint) -> Void, onClose: @escaping () -> Void
  ) {
    self.stickers = stickers
    self.hasPlaced = hasPlaced
    self.ownsAny = ownsAny
    _drag = drag
    self.onTap = onTap
    self.onDrop = onDrop
    self.onClose = onClose
  }

  private let cell = StickerArt.minimumTarget
  /// 指が いま ついているか。取り消されたとき（システムの横取りなど）は自動で false に戻るので、引っぱりの表示も消す。
  @GestureState private var touching = false

  /// 同じ絵を1山にまとめたもの（先頭は、いちばん新しい1枚。並びは入ってきた順）。
  private var piles: [(sticker: OwnedSticker, count: Int)] {
    var order: [String] = []
    var first: [String: OwnedSticker] = [:]
    var counts: [String: Int] = [:]
    for sticker in stickers {
      if first[sticker.sticker] == nil {
        order.append(sticker.sticker)
        first[sticker.sticker] = sticker
      }
      counts[sticker.sticker, default: 0] += 1
    }
    return order.compactMap { name in first[name].map { ($0, counts[name] ?? 1) } }
  }

  /// からのときの言葉。持っているかどうかで決める。
  private var emptyMessage: LocalizedStringKey {
    if hasPlaced { return "はった ステッカーを おすと、はがせるよ" }
    if ownsAny ?? false { return "ぜんぶ はってあるよ" }
    return "ステッカーは まだ ないよ"
  }

  var body: some View {
    HStack(spacing: 12) {
      ChildToolButton(title: "できた", systemImage: "checkmark", color: Theme.green) { onClose() }
        .accessibilityIdentifier("stickerTrayClose")
      if stickers.isEmpty {
        Text(emptyMessage)
          .font(.ui(24, bold: true))
          .foregroundStyle(Theme.ink.opacity(0.7))
          .frame(maxWidth: .infinity)
          .accessibilityIdentifier("stickerTrayEmpty")
      } else {
        ScrollView(.horizontal, showsIndicators: false) {
          // 同じ絵は1山にまとめる（数のバッジを付ける）。たくさん持っても重くならないよう、見える分だけ作る（D233）。
          LazyHStack(spacing: 8) {
            ForEach(Array(piles.enumerated()), id: \.element.sticker.id) { index, pile in
              item(pile.sticker, count: pile.count, index: index)
            }
          }
          .padding(.horizontal, 4)
        }
        .scrollDisabled(drag != nil)
        .scrollClipDisabled()
        .frame(maxWidth: .infinity)
      }
    }
    .padding(.horizontal, 12)
    .frame(height: cell + 20)
    .glassEffect(.regular.tint(.white.opacity(0.6)), in: .rect(cornerRadius: Theme.Radius.medium))
    // 入れ物を閉じたら、引っぱりの途中でも表示を消す。
    .onDisappear { drag = nil }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("stickerTray")
  }

  private func dragging(_ sticker: OwnedSticker) -> Bool { drag?.sticker.id == sticker.id }

  private func item(_ sticker: OwnedSticker, count: Int, index: Int) -> some View {
    Image(StickerArt.assetName(sticker.sticker))
      .resizable()
      .scaledToFit()
      .frame(width: cell - 8, height: cell - 8)
      .frame(width: cell, height: cell)
      .contentShape(.rect)
      // 山を引っぱっているあいだは、1枚ぶん減らして見せる（山ごとは消えない）。
      .opacity(dragging(sticker) && count <= 1 ? 0 : 1)
      .overlay(alignment: .topTrailing) {
        // 山の数（2枚以上のとき）。
        if count - (dragging(sticker) ? 1 : 0) > 1 {
          Text(verbatim: "\(count - (dragging(sticker) ? 1 : 0))")
            .font(.ui(20, bold: true))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .frame(minWidth: 30, minHeight: 30)
            .background(Theme.accent, in: .capsule)
            .padding(4)
            .allowsHitTesting(false)
        }
      }
      // 横にすべらせるのと両立するよう、上下に引っぱったときだけ、指についてくる。
      .simultaneousGesture(
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
          .updating($touching) { _, state, _ in state = true }
          .onChanged { value in
            let dx = value.translation.width
            let dy = value.translation.height
            if drag != nil || (dy < -24 && abs(dy) > abs(dx) * 0.35) {
              drag = StickerDrag(sticker: sticker, location: value.location)
            }
          }
          .onEnded { value in
            let moved = drag != nil
            let travelled = hypot(value.translation.width, value.translation.height)
            drag = nil
            if moved {
              onDrop(sticker, value.location)
            } else if travelled < 10 {
              onTap(sticker)
            }
          }
      )
      .onChange(of: touching) { _, now in
        if !now { drag = nil }
      }
      .onDisappear { drag = nil }
      .accessibilityElement()
      .accessibilityLabel("ステッカー、\(StickerArt.name(sticker.sticker))")
      .accessibilityHint("おすと はれる")
      .accessibilityAddTraits(.isButton)
      .accessibilityAction { onTap(sticker) }
      .accessibilityIdentifier("stickerTrayItem-\(index)")
  }
}

extension AnyTransition {
  /// ステッカーの入れ物が、下からすべって出入りする（D219）。
  static var stickerTray: AnyTransition {
    Motion.reduced ? .opacity : .move(edge: .bottom).combined(with: .opacity)
  }
}

/// 引っぱっているステッカー。指についてくる。`StickerTray.space` を付けた View に重ねる。
struct StickerGhost: View {
  var drag: StickerDrag?

  var body: some View {
    if let drag {
      Image(StickerArt.assetName(drag.sticker.sticker))
        .resizable()
        .scaledToFit()
        .frame(width: 128, height: 128)
        .rotationEffect(.degrees(-6))
        .softShadow(Theme.Shadow(color: .black.opacity(0.25), radius: 10, y: 8))
        .position(drag.location)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
  }
}

/// ステッカーの入れ物を開くボタン（押せる部分は 104pt 角より大きい。D101）。絵の上に浮かぶガラスの丸い四角。
struct StickerButton: View {
  /// 画面の部品としての名前。まちといえは両方 持ったままなので、別の名前にする。
  var identifier = "stickerButton"
  var action: () -> Void

  var body: some View {
    Button {
      action()
    } label: {
      VStack(spacing: 2) {
        Image(StickerArt.assetName("hoshi"))
          .resizable()
          .scaledToFit()
          .frame(width: 70, height: 66)
        Text("ステッカー").font(.ui(20, bold: true)).foregroundStyle(Theme.ink)
          .lineLimit(1).minimumScaleFactor(0.7)
      }
      .frame(width: 124, height: 116)
      .glassEffect(
        .regular.tint(.white.opacity(0.6)), in: .rect(cornerRadius: Theme.Radius.medium)
      )
      .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("ステッカー")
    .accessibilityIdentifier(identifier)
  }
}
