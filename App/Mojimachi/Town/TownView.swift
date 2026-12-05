import EntitlementKit
import PracticeKit
import RecordKit
import SpriteKit
import SwiftUI

/// わたしのまち（D8・D53・D219）。乗り物と動物は動きまわる。絵は画面いっぱい（端から端、下まで）で、操作は絵の上に浮かぶ。
struct TownView: View {
  private let store = ProgressStore.shared
  @State private var scene: TownScene

  /// いえ（いえの なか）へ行く。まちの中の いえの絵を おすと呼ぶ（D213）。nil なら、いえに入れない（はじめての流れのまち）。
  var onHouse: (() -> Void)?
  /// 「ことば」へ行く。何もない まちに出す案内の絵から呼ぶ（D219）。nil なら、案内は出さない。
  var onKotoba: (() -> Void)?
  /// 増えるたびに、いえが見える所へ すべっていく（いえのタブから まちのタブへ戻ったとき）。
  var focusToken = 0
  /// いま見えているか。見えていないあいだは、絵を止め、傾き・声・空・体の記録を始めない（D220）。
  var isActive = true
  /// 見えたことが一度でもあるか（空・体・傾き・声は、はじめて見えたときに始める）。
  @State private var activated = false
  /// 子どもが まちを横に動かしたか（動かせると知らせる しるしを消す）。
  @State private var hasScrolled = false

  /// ステッカーを貼る・はがす あいだ（§3.3・D54）。下の列が、ステッカーの入れ物になる。
  @State private var stickerMode: Bool
  @State private var drag: StickerDrag?
  /// まちの絵の場所（`StickerTray.space` の座標）。
  @State private var sceneFrame: CGRect = .zero
  @State private var tilt = TiltSensor()
  @Environment(\.scenePhase) private var scenePhase

  /// - Parameters:
  ///   - startsWithStickers: ステッカーの入れ物を開いて始める（おたのしみ ボックスの「まちに はる」から）。
  ///   - focusHouse: キャラクターのいえが見える所から始める（いえから「←」で戻ったとき。D213）。
  init(
    startsWithStickers: Bool = false, focusHouse: Bool = false, focusToken: Int = 0,
    onHouse: (() -> Void)? = nil, onKotoba: (() -> Void)? = nil, isActive: Bool = true
  ) {
    self.isActive = isActive
    let scene = TownScene()
    scene.focusHouse = focusHouse
    scene.canEnterHouse = onHouse != nil
    _scene = State(initialValue: scene)
    var stickers = startsWithStickers
    #if DEBUG
      // 確かめ用: `-stickerTray YES` で、ステッカーの入れ物を開いておく。
      if UserDefaults.standard.bool(forKey: "stickerTray") { stickers = true }
    #endif
    _stickerMode = State(initialValue: stickers)
    self.onHouse = onHouse
    self.onKotoba = onKotoba
    self.focusToken = focusToken
  }

  /// まちに貼ってあるステッカー。
  private var townStickers: [TownSticker] {
    store.stickers.compactMap { owned in
      guard let place = owned.placement, place.surface == .town else { return nil }
      return TownSticker(id: owned.id, sticker: owned.sticker, x: place.x, y: place.y)
    }
  }

  /// まだ貼っていないステッカー（新しい順）。
  private var looseStickers: [OwnedSticker] {
    store.stickers.filter { $0.placement == nil }.reversed()
  }

  /// 押して貼る: いま見えている空の、あいている所へ。
  private func stick(_ sticker: OwnedSticker) {
    let spot = scene.defaultStickerSpot(index: townStickers.count)
    store.placeSticker(sticker.id, on: .town, x: spot.x, y: spot.y)
    SoundPlayer.shared.play(.appear)
  }

  /// 引っぱって貼る: 指を はなした所へ。まちの絵の外なら、入れ物に もどる。
  private func drop(_ sticker: OwnedSticker, at point: CGPoint) {
    guard sceneFrame.contains(point) else { return }
    let spot = scene.stickerSpot(
      viewPoint: CGPoint(x: point.x - sceneFrame.minX, y: point.y - sceneFrame.minY))
    store.placeSticker(sticker.id, on: .town, x: spot.x, y: spot.y)
    SoundPlayer.shared.play(.appear)
  }

  /// いまの画面の向き（傾きの向きを合わせる）。
  private var orientation: UIInterfaceOrientation {
    scene.view?.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
  }

  /// まちの おもちゃばこに、物が入っているか（入りきらない物があるときだけ、おもちゃばこを出す）。
  private var hasBoxed: Bool { !store.board.boxed(ShelfGroup.town).isEmpty }

  /// 空のことばを書いた記録（まちの空が しばらく変わる。D172）。
  private var skyRecords: [SkyRecord] {
    #if DEBUG
      // 確かめ用: `-skyWord くも` で、そのことばを いま書いたことにする。
      if let word = UserDefaults.standard.string(forKey: "skyWord") {
        return [SkyRecord(word: word, date: Date())]
      }
    #endif
    return store.log.currentWords.map { SkyRecord(word: $0.word, date: $0.date) }
  }

  /// 体のことばを書いた記録（まちで主人公が その動きを見せる。D175）。
  private var bodyRecords: [BodyRecord] {
    #if DEBUG
      // 確かめ用: `-bodyWord て` で、そのことばを いま書いたことにする。
      if let word = UserDefaults.standard.string(forKey: "bodyWord") {
        return [BodyRecord(word: word, date: Date())]
      }
    #endif
    return store.log.currentWords.map { BodyRecord(word: $0.word, date: $0.date) }
  }

  /// すうじ あそび（D199）: いちばん新しく書いた数字（1〜9）の数のりんご。書いていなければ 0。
  private var appleCount: Int {
    #if DEBUG
      // 確かめ用: `-apples 5` で、その数を見せる。
      if UserDefaults.standard.object(forKey: "apples") != nil {
        return UserDefaults.standard.integer(forKey: "apples")
      }
    #endif
    return NumberPlay.appleCount(
      in: store.log.currentCharacters.map {
        NumberPlay.WriteRecord(
          characterID: $0.characterID, date: $0.date, passed: $0.passed, rescued: $0.rescued)
      },
      canPlay: { PurchaseStore.shared.entitlements.canPlayNumber($0) })
  }

  /// 何もない まち（物もステッカーも ない）か。案内の絵を出す。
  private var isEmpty: Bool { store.placed.isEmpty && store.stickers.isEmpty }

  var body: some View {
    // 絵は、画面いっぱい（端から端、下まで）。上の「←」・タブと、下の入れ物・ボタンは、絵の上に浮かせる（D219）。
    GeometryReader { proxy in
      ZStack(alignment: .bottom) {
        sceneView(size: proxy.size)
        if onKotoba != nil, isEmpty, !stickerMode {
          EmptyTownHint(onKotoba: { onKotoba?() })
            .padding(.bottom, max(proxy.safeAreaInsets.bottom, 24) + 24)
            .transition(.opacity)
        }
        if !hasScrolled, !stickerMode, scene.worldWidth > proxy.size.width * scene.zoom * 1.05 {
          ScrollHint()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            .padding(.trailing, 20)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
        controls
          .padding(.horizontal, 32)
          .padding(.bottom, max(proxy.safeAreaInsets.bottom, 12) + 12)
      }
      .animation(Motion.gentle, value: stickerMode)
      .animation(Motion.gentle, value: hasScrolled)
    }
    .ignoresSafeArea()
    .coordinateSpace(.named(StickerTray.space))
    .overlay { StickerGhost(drag: drag) }
    .onChange(of: focusToken) { scene.glideToHouse() }
  }

  /// まちの絵（SpriteKit）。
  private func sceneView(size: CGSize) -> some View {
    SpriteView(scene: scene, isPaused: !isActive)
      .onAppear {
        scene.size = size
        #if DEBUG
          debugSeedTown(store)
        #endif
        scene.setCharacter(store.mainCharacter)
        scene.show(board: store.board)
        scene.setApples(appleCount)
        startTreats()
        if isActive { activate() }
      }
      .onChange(of: isActive) { _, active in
        if active { activate() } else { tilt.stop() }
      }
      .onDisappear {
        tilt.stop()
        scene.onEnterHouse = nil
        scene.onPan = nil
      }
      .onChange(of: scenePhase) { _, phase in
        if phase == .active, isActive { startTilt() } else { tilt.stop() }
      }
      .onChange(of: store.stickerEvents) { scene.setStickers(townStickers) }
      .onChange(of: stickerMode) { _, on in scene.setStickerMode(on) }
      .onGeometryChange(for: CGRect.self) {
        $0.frame(in: .named(StickerTray.space))
      } action: {
        sceneFrame = $0
      }
      .accessibilityElement()
      .accessibilityLabel(Text("まちの ステッカー"))
      .accessibilityValue(Text(verbatim: "\(townStickers.count)"))
      .accessibilityIdentifier("townScene")
      // まちの絵の中のステッカーは VoiceOver で選べないので、はがす操作を別に用意する。
      .accessibilityAction(named: Text("ステッカーを 1まい はがす")) {
        if let last = townStickers.last { store.removeSticker(last.id) }
      }
      // いえの絵は VoiceOver で選べないので、入る操作を別に用意する（D213）。
      .accessibilityAction(named: Text("いえに はいる")) { onHouse?() }
      .onChange(of: store.placed) { scene.show(board: store.board) }
      .onChange(of: store.moves) { scene.show(board: store.board) }
      .onChange(of: store.mainCharacter) { _, character in scene.setCharacter(character) }
      .onChange(of: store.log.words) {
        guard activated else { return }
        scene.setSky(skyRecords)
        scene.setBody(bodyRecords)
      }
      .onChange(of: store.log.characters) { scene.setApples(appleCount) }
  }

  /// 下に浮かぶ、ステッカーの入れ物と おもちゃばこ（§3.3・D185）。入れ物は下からすべって出入りする。
  @ViewBuilder private var controls: some View {
    if stickerMode {
      StickerTray(
        stickers: looseStickers, hasPlaced: !townStickers.isEmpty, ownsAny: !store.stickers.isEmpty,
        drag: $drag, onTap: stick, onDrop: drop, onClose: { stickerMode = false }
      )
      .transition(.stickerTray)
    } else if !store.stickers.isEmpty || hasBoxed {
      HStack(spacing: 16) {
        // ステッカーを1枚でも持っていれば出す（何もないのに開く行き止まりを作らない）。
        if !store.stickers.isEmpty {
          StickerButton { stickerMode = true }
        }
        Spacer()
        // 入りきらない物があるときだけ出す（D74）。
        if hasBoxed {
          ToyBoxButton { ToyBoxPresenter.show(groups: ShelfGroup.town) }
        }
      }
      .transition(.opacity)
    }
  }

  /// ステッカーと傾きの準備。
  private func startTreats() {
    scene.setStickers(townStickers)
    scene.setStickerMode(stickerMode)
    // まちの絵（SKScene）が持つ closure は、この View を捕まえない（捕まえると、まちを開くたびに
    // 絵が解放されず溜まる。D194）。必要なものだけを、弱い参照か共有の物で持つ。
    let store = store
    let tilt = tilt
    scene.onStickerPeel = { id in store.removeSticker(id) }
    scene.onEnterHouse = onHouse
    let scrolled = $hasScrolled
    scene.onPan = { if !scrolled.wrappedValue { scrolled.wrappedValue = true } }
    scene.tiltProvider = { [weak scene] in
      let orientation =
        scene?.view?.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
      return tilt.tilt(orientation: orientation)
    }
  }

  /// まちが はじめて見えたときに、空・体・傾き・声を始める。2回目からは、傾きだけ もどす。
  private func activate() {
    startTilt()
    guard !activated else { return }
    activated = true
    scene.setSky(skyRecords)
    scene.setBody(bodyRecords)
    // 夜は、主人公が眠そうにする（§3.5）。声は、アプリを開いてから1回だけ。
    if TownClock.phase().isSleepy, !stickerMode, !Self.saidSleepy {
      Self.saidSleepy = true
      VoicePlayer.shared.speak(.townSleepy)
    }
  }

  /// まちが見えていて、「動きを減らす」がオフのときだけ、傾きを読む。
  private func startTilt() {
    guard !UIAccessibility.isReduceMotionEnabled else { return }
    tilt.start()
  }

  private static var saidSleepy = false
}

/// 何もない まちに出す案内（D219）。主人公と、ひとこと、「ことば」へ行ける絵。
private struct EmptyTownHint: View {
  var onKotoba: () -> Void

  var body: some View {
    VStack(spacing: 8) {
      SpeechBubble(tail: .down, tilt: -2) {
        Text("ことばを かくと、\nここに でてくるよ")
          .font(.ui(32, bold: true))
          .fixedSize(horizontal: false, vertical: true)
      }
      .accessibilityIdentifier("townEmptyHint")
      HStack(alignment: .bottom, spacing: 24) {
        MainCharacterArt(character: ProgressStore.shared.mainCharacter, size: 190)
        Button(action: onKotoba) {
          VStack(spacing: 4) {
            Image("part-home-kotoba")
              .resizable().scaledToFit()
              .frame(width: 110, height: 110)
              .accessibilityHidden(true)
            Text("ことば").font(.ui(28, bold: true)).foregroundStyle(Theme.ink)
          }
          .frame(width: 164, height: 170)
          .background(.white, in: .rect(cornerRadius: Theme.Radius.medium, style: .continuous))
          .softShadow()
          .contentShape(.rect)
        }
        .buttonStyle(.childPress)
        .accessibilityLabel("ことば")
        .accessibilityIdentifier("townEmptyKotoba")
      }
    }
  }
}

/// まちが横に動かせると知らせる、右はしの矢印（動かすと消える）。
private struct ScrollHint: View {
  @State private var nudge = false

  var body: some View {
    Image(systemName: "chevron.right")
      .font(.system(size: 36, weight: .bold))
      .foregroundStyle(Theme.ink)
      .frame(width: 72, height: 72)
      .glassEffect(.regular.tint(.white.opacity(0.6)), in: .circle)
      .offset(x: nudge ? 6 : -6)
      .onAppear {
        guard !Motion.reduced else { return }
        withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { nudge = true }
      }
      .accessibilityHidden(true)
  }
}

#if DEBUG
  /// 確かめ用: `-seedTown YES` で、8つの型（のりもの・どうぶつ・服・空を飛ぶ物・景色・水の生きもの・こうえんの物・いえの物）を置く（D168・D170・D173・D185）。
  @MainActor func debugSeedTown(_ store: ProgressStore) {
    guard UserDefaults.standard.bool(forKey: "seedTown"), store.placed.isEmpty else { return }
    let seeds = [
      "かたつむり", "てんとうむし", "ちょう", "ほたる", "もも", "すいか", "だんご", "おにぎり",
      "くるま", "いぬ", "ひこうき", "ねこ", "ききゅう", "でんしゃ", "はと", "うま", "すずめ", "ふく", "ぼうし", "ゆかた",
      "にんじゃ", "おひめさま", "おうさま", "まほうつかい", "かいぞく", "だいく", "せんせい", "おいしゃさん", "おまわりさん",
      "しょうぼうし",
      "さくら", "ひまわり", "たんぽぽ", "りんご", "みかん", "いちご", "にんじん", "だいこん", "かぼちゃ",
      "たこ", "さかな", "くじら", "かめ", "くらげ", "かえる",
      "ぶらんこ", "すべりだい", "こま", "たいこ", "ふうせん", "けんだま", "つみき", "もっきん",
      // 景色（D174）。新しい12個まで出るので、これが後ろに来る。
      "やま", "がっこう", "いえ", "しんごう", "ふみきり", "まつ", "きのこ", "どんぐり", "あさがお", "たき",
      // いえの物（D185）。棚4つ・床2つ・壁2つに入りきらない物は、おもちゃばこ。
      "なべ", "おわん", "はし", "おさら", "やかん", "せっけん", "いす", "つくえ", "ふとん", "とけい", "かがみ",
      // 季節の飾り（§3.4）。つるす物・立てる物・空の物。
      "こいのぼり", "ゆきだるま", "はなび", "ちょうちん", "かどまつ", "ふうりん",
    ]
    // 1つずつ、時間をずらして置く（おもちゃばこの計算は、手に入れた時間の順。D82）。
    let start = Date().addingTimeInterval(-Double(seeds.count) * 60)
    for (index, text) in seeds.enumerated() {
      guard let item = WordArt.words.first(where: { $0.entry.text == text }) else {
        continue
      }
      store.place(
        PlacedObject(
          date: start.addingTimeInterval(Double(index) * 60), word: text, symbol: item.asset,
          kind: item.entry.kind))
    }
  }
#else
  @MainActor func debugSeedTown(_ store: ProgressStore) {}
#endif
