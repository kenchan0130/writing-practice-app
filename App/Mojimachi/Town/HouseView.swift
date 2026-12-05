import PracticeKit
import RecordKit
import SoundKit
import SpriteKit
import SwiftUI

/// キャラクターのいえ（いえの なか。§3.1・§3.4・D185・D213）。
/// 部屋に いえの物が並び、主人公が使う。ステッカーは、かべ・ゆか・かぐ、どこにでも貼れる。
/// 下の列に、クローゼット・ステッカー・おもちゃばこの入口。題は出さない（上の「いえ」のタブが題になる。D212）。
struct HouseView: View {
  var onCloset: () -> Void

  private let store = ProgressStore.shared
  @State private var scene = HouseScene()
  @State private var stickerMode = false
  @State private var drag: StickerDrag?
  /// 部屋の絵の場所（`StickerTray.space` の座標）。
  @State private var sceneFrame: CGRect = .zero

  /// いえの なかに貼ってあるステッカー。
  private var houseStickers: [TownSticker] {
    store.stickers.compactMap { owned in
      guard let place = owned.placement, place.surface == .house else { return nil }
      return TownSticker(id: owned.id, sticker: owned.sticker, x: place.x, y: place.y)
    }
  }

  /// まだ貼っていないステッカー（新しい順）。
  private var looseStickers: [OwnedSticker] {
    store.stickers.filter { $0.placement == nil }.reversed()
  }

  /// 押して貼る: かべの あいている所へ。
  private func stick(_ sticker: OwnedSticker) {
    let spot = scene.defaultStickerSpot(index: houseStickers.count)
    store.placeSticker(sticker.id, on: .house, x: spot.x, y: spot.y)
    SoundPlayer.shared.play(.appear)
  }

  /// 引っぱって貼る: 指を はなした所へ。部屋の絵の外なら、入れ物に もどる。
  private func drop(_ sticker: OwnedSticker, at point: CGPoint) {
    guard sceneFrame.contains(point) else { return }
    let spot = scene.stickerSpot(
      viewPoint: CGPoint(x: point.x - sceneFrame.minX, y: point.y - sceneFrame.minY))
    store.placeSticker(sticker.id, on: .house, x: spot.x, y: spot.y)
    SoundPlayer.shared.play(.appear)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      GeometryReader { proxy in
        SpriteView(scene: scene)
          .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.paper))
          .softShadow()
          .onAppear {
            scene.size = proxy.size
            #if DEBUG
              debugSeedTown(store)
            #endif
            scene.setCharacter(store.mainCharacter)
            scene.show(store.board)
            scene.onStickerPeel = { [store] id in store.removeSticker(id) }
            scene.setStickers(houseStickers)
            #if DEBUG
              // 確かめ用: `-toyBox YES` で、おもちゃばこを開いておく。
              if UserDefaults.standard.bool(forKey: "toyBox") {
                ToyBoxPresenter.show(groups: ShelfGroup.house)
              }
              // 確かめ用: `-houseStickerTray YES` で、ステッカーの入れ物を開いておく。
              if UserDefaults.standard.bool(forKey: "houseStickerTray") { stickerMode = true }
            #endif
          }
          .onDisappear { scene.onStickerPeel = nil }
          .onChange(of: store.placed) { scene.show(store.board) }
          .onChange(of: store.moves) { scene.show(store.board) }
          .onChange(of: store.mainCharacter) { _, character in scene.setCharacter(character) }
          .onChange(of: store.stickerEvents) { scene.setStickers(houseStickers) }
          .onChange(of: stickerMode) { _, on in scene.setStickerMode(on) }
          .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(StickerTray.space)) } action: {
            sceneFrame = $0
          }
          .accessibilityElement()
          .accessibilityLabel("いえの なか")
          .accessibilityValue(Text(verbatim: "\(houseStickers.count)"))
          .accessibilityIdentifier("houseScene")
          .accessibilityAction(named: Text("ステッカーを 1まい はがす")) {
            if let last = houseStickers.last { store.removeSticker(last.id) }
          }
      }
      if stickerMode {
        StickerTray(
          stickers: looseStickers, hasPlaced: !houseStickers.isEmpty, drag: $drag,
          onTap: stick, onDrop: drop, onClose: { stickerMode = false })
      } else {
        HStack(spacing: 16) {
          ChildToolButton(title: "クローゼット", systemImage: "hanger", color: Theme.blue) {
            onCloset()
          }
          .accessibilityIdentifier("closetButton")
          if !store.stickers.isEmpty {
            StickerButton { stickerMode = true }
          }
          Spacer()
          ToyBoxButton { ToyBoxPresenter.show(groups: ShelfGroup.house) }
        }
      }
    }
    .coordinateSpace(.named(StickerTray.space))
    .overlay { StickerGhost(drag: drag) }
    .padding(.horizontal, 32)
    .padding(.top, 8)
    .padding(.bottom, 24)
  }
}
