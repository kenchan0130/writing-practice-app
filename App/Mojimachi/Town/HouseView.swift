import PracticeKit
import RecordKit
import SoundKit
import SpriteKit
import SwiftUI

/// キャラクターのいえ（いえの なか。§3.1・§3.4・D185・D213）。
/// 部屋に いえの物が並び、主人公が使う。ステッカーは、かべ・ゆか・かぐ、どこにでも貼れる。
/// たんす（クローゼット）とおもちゃばこは、部屋の家具で、押すと開く。下の列は ステッカーだけ（D219）。題は出さない（上の「いえ」のタブが題になる。D212）。
struct HouseView: View {
  var onCloset: () -> Void
  /// いま見えているか。見えていないあいだは、絵を止める。
  var isActive = true

  private let store = ProgressStore.shared
  @State private var scene = HouseScene()
  @State private var sceneShown = false
  /// 1度 描き終えたか（描く前に止めると、見せたとき 空のままになる）。
  @State private var drawn = false
  /// 部屋を作って、絵を出したか。
  @State private var ready = false
  @State private var stickerMode = false
  /// おもちゃばこの入れ物を開いているあいだ（D233）。
  @State private var toyMode = false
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

  /// 入れ物（おもちゃばこ）を開く。ステッカーの入れ物とは、同時には開かない（D233）。
  private func openToyBox() {
    guard !toyMode else { return }
    stickerMode = false
    toyMode = true
    scene.setToyMode(true)
    ToyBoxVoice.sayOpen()
  }

  private func closeToyBox() {
    guard toyMode else { return }
    toyMode = false
    scene.setToyMode(false)
  }

  var body: some View {
    // 部屋の絵は画面いっぱい。たんす（クローゼット）とおもちゃばこは、部屋の家具として置き、押すと開く（D219）。
    GeometryReader { proxy in
      ZStack(alignment: .bottom) {
        sceneView(size: proxy.size)
        furniture(size: proxy.size, safeBottom: proxy.safeAreaInsets.bottom)
        controls
          .padding(.horizontal, 32)
          .padding(.bottom, max(proxy.safeAreaInsets.bottom, 12) + 12)
      }
      .animation(Motion.gentle, value: stickerMode)
      .animation(Motion.gentle, value: toyMode)
    }
    .ignoresSafeArea()
    .coordinateSpace(.named(StickerTray.space))
    .overlay { StickerGhost(drag: drag) }
  }

  /// 家具（たんす・おもちゃばこ）。部屋の左右のすみの、床に置く。
  private func furniture(size: CGSize, safeBottom: CGFloat) -> some View {
    let side = HouseScene.furnitureSide(size)
    let floorY = size.height * 0.8
    // 左下のステッカーのボタン（高さ 116pt。下の列の内側）の上に、おもちゃばこの底をおさめる（かさならない）。
    let stickerTop = size.height - (max(safeBottom, 12) + 12) - 116
    let chestBottom = min(floorY, stickerTop - 16)
    return ZStack {
      FurnitureButton(
        asset: "part-house-toybox-furniture", label: "おもちゃばこ", identifier: "houseToyBox",
        side: side * 0.95
      ) {
        openToyBox()
      }
      .position(x: HouseScene.toyBoxCenterX(size), y: chestBottom - side * 0.475)
      FurnitureButton(
        asset: "part-closet-tansu", label: "クローゼット", identifier: "closetButton",
        side: side * 1.2
      ) {
        onCloset()
      }
      .position(x: HouseScene.closetCenterX(size), y: floorY - side * 0.6)
    }
    .frame(width: size.width, height: size.height)
  }

  /// 部屋を作って、絵を出す。物・主人公・ステッカーを先に渡し、大きさを最後に渡す（大きさが決まると作るので、2回 作らない）。
  /// 絵（SpriteView）は、作ってから出す（出すと すぐ描くので、先に出すと 大きさが決まるたびに作り直す。D230）。
  private func start(size: CGSize) {
    guard !ready else { return }
    #if DEBUG
      debugSeedTown(store)
    #endif
    scene.onStickerPeel = { [store] id in store.removeSticker(id) }
    scene.onToyPutAway = { [store] id in store.putAway(id) }
    scene.setCharacter(store.mainCharacter)
    scene.show(store.board)
    scene.setStickers(houseStickers)
    scene.size = size
    ready = true
    #if DEBUG
      // 確かめ用: `-toyBox YES` で、おもちゃばこを開いておく。
      if UserDefaults.standard.bool(forKey: "toyBox") { openToyBox() }
      // 確かめ用: `-houseStickerTray YES` で、ステッカーの入れ物を開いておく。
      if UserDefaults.standard.bool(forKey: "houseStickerTray") { stickerMode = true }
    #endif
  }

  /// 部屋の絵（SpriteKit）。
  private func sceneView(size: CGSize) -> some View {
    ZStack {
      Color.clear
      if ready {
        SpriteView(scene: scene, isPaused: !isActive && drawn)
      }
    }
    // 大きさが決まって絵ができてから、ふわっと見せる（作っている途中を見せない。D222）。
    .opacity(sceneShown ? 1 : 0)
    .task {
      // 見えていない いえは、まちが出てから作る（まちの はじまりを、重い作りで止めない。D230）。
      if !isActive { try? await Task.sleep(for: .milliseconds(450)) }
      start(size: size)
      try? await Task.sleep(for: .milliseconds(120))
      withAnimation(Motion.fade) { sceneShown = true }
      try? await Task.sleep(for: .milliseconds(300))
      drawn = true
    }
    .onDisappear {
      scene.onStickerPeel = nil
      scene.onToyPutAway = nil
    }
    .onChange(of: isActive) { _, active in
      // 見えなくなるときは、入れ物を閉じる（物を ゆらしたまま残さない）。
      if !active { closeToyBox() }
      // 作る前に見えたら、待たずに作る。
      if active { start(size: sceneFrame.width > 0 ? sceneFrame.size : size) }
    }
    .onChange(of: store.placed) { scene.show(store.board) }
    .onChange(of: store.moves) { scene.show(store.board) }
    .onChange(of: store.mainCharacter) { _, character in scene.setCharacter(character) }
    .onChange(of: store.stickerEvents) { scene.setStickers(houseStickers) }
    .onChange(of: stickerMode) { _, on in scene.setStickerMode(on) }
    .onGeometryChange(for: CGRect.self) {
      $0.frame(in: .named(StickerTray.space))
    } action: {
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

  /// 下に浮かぶ列。ふだんは ステッカーのボタンだけ。ステッカーを貼るあいだと、おもちゃばこを開いたあいだは、入れ物が下からすべって出る。
  @ViewBuilder private var controls: some View {
    if toyMode {
      ToyBoxTray(
        objects: store.board.boxed(ShelfGroup.house),
        onTakeOut: { object in
          store.takeOut(object.id)
          SoundPlayer.shared.play(.appear)
          VoicePlayer.shared.speak(object.word)
        },
        onAll: { ToyBoxPresenter.show(groups: ShelfGroup.house) },
        onClose: closeToyBox
      )
      .transition(.stickerTray)
    } else if stickerMode {
      StickerTray(
        stickers: looseStickers, hasPlaced: !houseStickers.isEmpty,
        ownsAny: !store.stickers.isEmpty, drag: $drag, onTap: stick, onDrop: drop,
        onClose: { stickerMode = false }
      )
      .transition(.stickerTray)
    } else if !store.stickers.isEmpty {
      HStack {
        StickerButton(identifier: "houseStickerButton") { stickerMode = true }
        Spacer()
      }
      .transition(.opacity)
    }
  }
}

/// 部屋に置いた家具。押すと、ぴょんと はねてから開く。
private struct FurnitureButton: View {
  var asset: String
  var label: LocalizedStringKey
  var identifier: String
  var side: CGFloat
  var action: () -> Void

  @State private var hop = false

  var body: some View {
    Button {
      // 開く操作はすぐ呼び、はねるのは見た目だけ（遅れて呼ぶと、画面を離れたあとに開いてしまう）。
      withAnimation(Motion.pop) { hop = true }
      withAnimation(Motion.pop.delay(0.18)) { hop = false }
      action()
    } label: {
      Image(asset)
        .resizable()
        .scaledToFit()
        .frame(width: side, height: side)
        .offset(y: hop ? -14 : 0)
        .frame(minWidth: 104, minHeight: 104)
        .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel(label)
    .accessibilityIdentifier(identifier)
  }
}
