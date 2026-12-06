import PracticeKit
import SwiftUI

/// おもちゃばこの入れ物（D233）。ステッカーの入れ物（`StickerTray`）と同じ場所・同じ形で、下からすべって出る。
/// しまった物が いちばん左に並ぶ。入れ物の物を押すと、まち（いえ）に ぽんと出る。入れ物は開いたまま。
/// 12個をこえたら、右はしの「ぜんぶ みる」から、大きなパネル（`ToyBoxPanel`）が開く。
/// 閉じるのは、右上の「×」。数字・エラーは出さない（D117）。
struct ToyBoxTray: View {
  /// 入れ物の中の物（しまった物が先頭）。
  var objects: [PlacedObject]
  var onTakeOut: (PlacedObject) -> Void
  var onAll: () -> Void
  var onClose: () -> Void

  /// 入れ物に並べる数。これをこえたら「ぜんぶ みる」を出す。
  static let visibleLimit = 12
  private let cell = StickerArt.minimumTarget

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      LazyHStack(spacing: 8) {
        if objects.isEmpty {
          Text("おもちゃばこは からっぽだよ")
            .font(.ui(24, bold: true))
            .foregroundStyle(Theme.ink.opacity(0.7))
            .frame(minWidth: 320, minHeight: cell)
            .accessibilityIdentifier("toyBoxTrayEmpty")
        }
        ForEach(Array(objects.prefix(Self.visibleLimit))) { object in item(object) }
        if objects.count > Self.visibleLimit { allCell }
      }
      .padding(.horizontal, 4)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .scrollClipDisabled()
    .padding(.horizontal, 12)
    .frame(height: cell + 20)
    .glassEffect(.regular.tint(.white.opacity(0.6)), in: .rect(cornerRadius: Theme.Radius.medium))
    .overlay(alignment: .topTrailing) { closeButton.offset(x: 12, y: -80) }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("toyBoxTray")
  }

  private func item(_ object: PlacedObject) -> some View {
    Button {
      onTakeOut(object)
    } label: {
      VStack(spacing: 0) {
        Image(WordArt.assetName(for: object.word))
          .resizable()
          .scaledToFit()
          .frame(width: cell - 36, height: cell - 36)
        Text(object.word)
          .font(.learning(18))
          .foregroundStyle(Theme.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.5)
      }
      .frame(width: cell, height: cell)
      .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("\(object.word)を だす")
    .accessibilityIdentifier("toyBoxItem-\(object.word)")
  }

  /// 右はしの「ぜんぶ みる」。
  private var allCell: some View {
    Button {
      onAll()
    } label: {
      VStack(spacing: 2) {
        Image(systemName: "square.grid.2x2.fill")
          .font(.system(size: 40, weight: .bold))
          .foregroundStyle(Theme.blue)
        Text("ぜんぶ みる").font(.ui(18, bold: true)).foregroundStyle(Theme.ink)
          .lineLimit(1).minimumScaleFactor(0.6)
      }
      .frame(width: cell + 12, height: cell)
      .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("ぜんぶ みる")
    .accessibilityIdentifier("toyBoxTrayAll")
  }

  /// 右上の丸い「×」（押せる部分は 104pt。ダイアログの「×」と同じ形）。
  private var closeButton: some View {
    Button {
      onClose()
    } label: {
      Image(systemName: "xmark")
        .font(.system(size: 36, weight: .bold))
        .foregroundStyle(Theme.ink)
        .frame(width: 88, height: 88)
        .background(.white, in: .circle)
        .softShadow()
        .frame(width: 104, height: 104)
        .contentShape(.circle)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("とじる")
    .accessibilityIdentifier("toyBoxTrayClose")
  }
}

/// 入れ物の声（D233）。「おすと おもちゃばこに はいるよ」は、アプリを開いてから はじめて開いたとき1回だけ。
@MainActor
enum ToyBoxVoice {
  private static var saidOpen = false

  static func sayOpen() {
    guard !saidOpen else { return }
    saidOpen = true
    VoicePlayer.shared.speak(.toyBoxOpen)
  }
}
