import ContentModel
import EntitlementKit
import RecordKit
import SwiftUI

/// ずかん（D35・D74・D82・D181）。集めたことばをテーマごとに見返す。
/// 書いたことばは絵と★（書いた回数。多くても3）。絵を押すと、ひとことの説明を声で読む。
/// まだ書いていないことばは、場所の色の板に白い影絵。押すと、まん中に紙のカード（`PopPresenter`）が開き、
/// 「かいて みよう」と言い、大きな「かく」で書く画面へ行ける（D220・D222）。
/// 鍵つきのことばは、うすい色の絵に鍵の印（D222。以前は「zzz」。D220）。押すと鍵の画面（D3・D160）。
/// 子どもの画面なので、エラー・価格は出さない。
struct ZukanView: View {
  /// ことばを書く画面へ。
  var onWrite: (String) -> Void
  /// 鍵つきのことばを押した（鍵の画面へ）。
  var onLocked: (LockTarget) -> Void = { _ in }

  private let store = ProgressStore.shared
  private let purchases = PurchaseStore.shared
  /// 表紙にステッカーを貼る・はがす あいだ（§3.3・D54）。
  @State private var stickerMode = false
  @State private var drag: StickerDrag?
  /// 表紙の場所（`StickerTray.space` の座標）。
  @State private var coverFrame: CGRect = .zero
  /// スクロールした量（表紙がたたまれて、小さな見出しになる。D220）。
  @State private var scrolled: CGFloat = 0
  /// 絵の格子の幅（列の数を決める。見出し・表紙と左右の端をそろえる）。
  @State private var contentWidth: CGFloat = 800

  /// 表紙の高さ。これだけスクロールすると、小さな見出しが出る。
  static let coverHeight: CGFloat = 150

  var body: some View {
    let counts = store.log.wordWriteCounts
    let sections = Zukan.sections(
      index: WordArt.index, writtenCounts: counts,
      availability: WordAccess.availability(entitlements: purchases.entitlements))
    ScrollViewReader { scroll in
      ScrollView {
        VStack(spacing: 28) {
          // 表紙。ステッカーのボタンは、表紙の外（右）に置く（表紙のステッカーとかさならない）。
          HStack(alignment: .bottom, spacing: 16) {
            ZukanCover(
              stickers: coverStickers, stickerMode: stickerMode,
              onPeel: { store.removeSticker($0.id) }
            )
            .id("zukanCover")
            .onGeometryChange(for: CGRect.self) {
              $0.frame(in: .named(StickerTray.space))
            } action: {
              coverFrame = $0
            }
            if !store.stickers.isEmpty, !stickerMode {
              StickerButton {
                withAnimation(Motion.gentle) { stickerMode = true }
                scroll.scrollTo("zukanCover", anchor: .top)
              }
              .transition(.scale.combined(with: .opacity))
            }
          }
          // 表紙は「←」の右から始める（「←」と かさねない。D222）。
          .padding(.leading, BackButton.size + 16)
          .animation(Motion.gentle, value: stickerMode)
          ForEach(sections) { section in
            sectionView(section, counts: counts)
          }
        }
        .padding(.horizontal, 32)
        .padding(.top, 12)
        .padding(.bottom, 24)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { contentWidth = $0 - 64 }
      }
      // 上は、たたんだ見出しの下から。
      .childScrollBar(top: BackButton.size + 40)
      .onScrollGeometryChange(for: CGFloat.self) {
        $0.contentOffset.y + $0.contentInsets.top
      } action: { _, offset in
        scrolled = offset
      }
    }
    .overlay(alignment: .top) { compactHeader }
    .safeAreaInset(edge: .bottom) {
      if stickerMode {
        StickerTray(
          stickers: looseStickers, hasPlaced: !coverStickers.isEmpty, drag: $drag,
          onTap: stick, onDrop: drop, onClose: { stickerMode = false }
        )
        .padding(.horizontal, 32)
        .padding(.bottom, 12)
      }
    }
    .coordinateSpace(.named(StickerTray.space))
    .overlay { StickerGhost(drag: drag) }
    .accessibilityIdentifier("zukan")
  }

  /// 表紙がスクロールで見えなくなったら、かわりに出る小さな見出し（「←」と同じ段。D220）。
  private var compactHeader: some View {
    let progress = min(max((scrolled - (Self.coverHeight - 60)) / 60, 0), 1)
    return HStack(spacing: 12) {
      MainCharacterArt(character: store.mainCharacter, size: 64, pose: .wave)
      Text(ZukanCover.title(name: store.currentProfile?.name))
        .font(.ui(34, bold: true))
        .foregroundStyle(Theme.ink)
    }
    .frame(maxWidth: .infinity)
    .frame(height: BackButton.size + 24)
    .background(.ultraThinMaterial.opacity(progress))
    .background(Theme.background.opacity(0.6 * progress))
    .opacity(progress)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  // MARK: - 表紙のステッカー（§3.3・D54）

  /// 表紙に貼ってあるステッカー。
  private var coverStickers: [OwnedSticker] {
    store.stickers.filter { $0.placement?.surface == .zukan }
  }

  /// まだ貼っていないステッカー（新しい順）。
  private var looseStickers: [OwnedSticker] {
    store.stickers.filter { $0.placement == nil }.reversed()
  }

  /// 押して貼る: 表紙の、題と かさならない所へ（貼ってある数で順に変える）。
  private func stick(_ sticker: OwnedSticker) {
    let count = coverStickers.count
    let spot = ZukanCover.spots[count % ZukanCover.spots.count]
    // 2まわり目からは、少し ずらして重ねる。
    let shift = Double(count / ZukanCover.spots.count) * 0.03
    store.placeSticker(sticker.id, on: .zukan, x: spot.x + shift, y: spot.y + shift)
    SoundPlayer.shared.play(.appear)
  }

  /// 引っぱって貼る: 指を はなした所へ。表紙の外なら、入れ物に もどる。
  private func drop(_ sticker: OwnedSticker, at point: CGPoint) {
    guard coverFrame.contains(point), coverFrame.width > 0, coverFrame.height > 0 else { return }
    let spot = StickerBook.clamped(
      x: Double((point.x - coverFrame.minX) / coverFrame.width),
      y: Double((point.y - coverFrame.minY) / coverFrame.height))
    store.placeSticker(sticker.id, on: .zukan, x: spot.x, y: spot.y)
    SoundPlayer.shared.play(.appear)
  }

  // MARK: - テーマごとの絵

  private func sectionView(_ section: ZukanSection, counts: [String: Int]) -> some View {
    let color = PlaceStyle.color(section.theme.placeID)
    let columnCount = max(2, Int((contentWidth + 20) / 210))
    return VStack(alignment: .leading, spacing: 14) {
      Text(section.theme.name)
        .font(.ui(30, bold: true))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(color, in: .capsule)
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: 20), count: columnCount),
        spacing: 20
      ) {
        ForEach(section.entries) { entry in
          ZukanCard(entry: entry, color: color) { tapped(entry, color: color) }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  // MARK: - 選んだことば（まん中の紙のカード。D222）

  private static let detailID = "zukanWord"

  private func closeDetail() { PopPresenter.shared.dismiss(id: Self.detailID) }

  @ViewBuilder
  private func detail(word: String, color: Color, counts: [String: Int]) -> some View {
    let state = Zukan.state(of: word, writtenCounts: counts, isLocked: isLocked)
    VStack(spacing: 20) {
      Image(WordArt.assetName(for: word))
        .renderingMode(state.isWritten ? .original : .template)
        .resizable().scaledToFit()
        .foregroundStyle(.white)
        .padding(16)
        .frame(width: 180, height: 180)
        .background(color, in: .rect(cornerRadius: Theme.Radius.medium))
        .accessibilityHidden(true)
      switch state {
      case .written:
        VStack(spacing: 6) {
          Text(word).font(.learning(40)).foregroundStyle(Theme.ink)
          if let note = WordNotes.note(for: word) {
            Text(note).font(.learning(26)).foregroundStyle(Theme.inkSoft)
              .multilineTextAlignment(.center)
          }
        }
      case .unwritten:
        Text("かいて みよう").font(.ui(34, bold: true)).foregroundStyle(Theme.ink)
      case .locked:
        EmptyView()
      }
      if !EnglishWords.words(for: word).isEmpty {
        HStack(spacing: 12) { englishChips(for: word) }
      }
      Button {
        closeDetail()
        // 書いたあとで また鍵がかかったことば（返金など）は、書く画面でなく鍵のカードへ（D223）。
        if let lock = WordAccess.lockTarget(of: word, entitlements: purchases.entitlements) {
          onLocked(lock)
        } else {
          onWrite(word)
        }
      } label: {
        Text("かく")
      }
      .buttonStyle(PillButtonStyle(color: Theme.accent, minWidth: 260))
      .accessibilityIdentifier(state.isWritten ? "zukanWriteAgain" : "zukanWrite")
    }
    .padding(.horizontal, 12)
    .frame(width: 420)
  }

  /// 英語のことばがあるときの「ABC」の印（D93・D199）。押すと英語の声で読む。鍵のかかる英語のことばは、鍵の印で、
  /// 押すと「おねがい」。ずかんの★は日本語のことばだけで数える（英語は別の記録）。
  @ViewBuilder
  private func englishChips(for word: String) -> some View {
    let entitlements = purchases.entitlements
    ForEach(EnglishWords.words(for: word), id: \.text) { english in
      let lock = WordAccess.lockTarget(of: english.text, entitlements: entitlements)
      Button {
        if let lock {
          closeDetail()
          onLocked(lock)
        } else {
          VoicePlayer.shared.speak(english.text)
        }
      } label: {
        HStack(spacing: 8) {
          Text("ABC").font(.ui(22, bold: true)).foregroundStyle(Theme.blue)
          if lock != nil {
            Image(systemName: "lock.fill").font(.system(size: 26)).foregroundStyle(Theme.inkSoft)
          } else {
            Text(english.text).font(.learning(34)).foregroundStyle(Theme.ink)
          }
        }
        .padding(.horizontal, 20)
        .frame(minWidth: 104, minHeight: 104)
        .background(Theme.blue.opacity(0.15), in: .rect(cornerRadius: Theme.Radius.button))
      }
      .buttonStyle(.childPress)
      .accessibilityLabel(lock == nil ? english.text : String(localized: "かぎの かかった ことば"))
      .accessibilityIdentifier("zukanEnglish-\(english.text)")
    }
  }

  // MARK: - 押したとき

  private func tapped(_ entry: ZukanEntry, color: Color) {
    if entry.state != .locked {
      let counts = store.log.wordWriteCounts
      PopPresenter.shared.show(
        id: Self.detailID, dismissesOnBackdrop: true, closeIdentifier: "zukanClose"
      ) {
        detail(word: entry.word, color: color, counts: counts)
      }
    }
    switch entry.state {
    case .written:
      if let note = WordNotes.note(for: entry.word) {
        VoicePlayer.shared.speak(note)
      } else {
        VoicePlayer.shared.speak(entry.word)
      }
    case .unwritten:
      VoicePlayer.shared.speak(.zukanHint)
    case .locked:
      if let target = WordAccess.lockTarget(
        of: entry.word, entitlements: purchases.entitlements)
      {
        onLocked(target)
      }
    }
  }

  /// ことばを書くのに鍵がかかっているか（字のどれかが書けないとき）。
  /// おためしのことば（バス）は書けるので、鍵ではない（D93）。
  private func isLocked(_ word: String) -> Bool {
    WordAccess.lockTarget(of: word, entitlements: purchases.entitlements) != nil
  }
}

/// ずかんのカード1枚。書いたことばは絵と★、まだは場所の色の板に白い影絵（「？」は出さない）、
/// 鍵つきは うすい色の絵に鍵の印（D220・D222）。押せる大きさは 190pt 角ほど（104pt 以上。D101）。
private struct ZukanCard: View {
  var entry: ZukanEntry
  var color: Color
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: 8) {
        art
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .padding(.horizontal, 12)
        footer
          .frame(height: 44)
      }
      // 絵は、右上の「ABC」の印の下から（印と かさならない。D222）。
      .padding(.top, 46)
      .padding(.bottom, 10)
      .frame(height: 236)
      .background(color, in: .rect(cornerRadius: Theme.Radius.card))
      .overlay {
        RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(.white.opacity(0.8), lineWidth: 5)
      }
      .softShadow()
      .overlay(alignment: .topTrailing) {
        // 英語のことばがあるときの「ABC」の印（D93）。色は塗らない。
        if !EnglishWords.words(for: entry.word).isEmpty, entry.state != .locked {
          Text("ABC").font(.ui(18, bold: true)).foregroundStyle(Theme.ink)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(.white.opacity(0.9), in: .capsule)
            .padding(10)
            .accessibilityHidden(true)
        }
      }
    }
    .buttonStyle(.childPress)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityIdentifier("zukan-\(entry.word)")
    .accessibilityAddTraits(.isButton)
  }

  private var label: String {
    switch entry.state {
    case .written(let stars): "\(entry.word)、ほし \(stars)"
    case .unwritten: "まだ かいていない ことば"
    case .locked: "かぎの かかった ことば"
    }
  }

  /// 書いたことばはもとの絵、まだは白い影絵（絵の形だけを塗りつぶす）、鍵つきは うすい色の絵。
  @ViewBuilder
  private var art: some View {
    let image = Image(WordArt.assetName(for: entry.word))
    switch entry.state {
    case .written:
      image.resizable().scaledToFit().accessibilityHidden(true)
    case .unwritten:
      image.renderingMode(.template).resizable().scaledToFit()
        .foregroundStyle(.white)
        .shadow(color: Theme.ink.opacity(0.12), radius: 2, y: 2)
        .accessibilityHidden(true)
    case .locked:
      image.resizable().scaledToFit().sleepingPicture().accessibilityHidden(true)
    }
  }

  @ViewBuilder
  private var footer: some View {
    switch entry.state {
    case .written(let stars):
      HStack(spacing: 4) {
        ForEach(1...Zukan.maxStars, id: \.self) { index in
          Image(systemName: index <= stars ? "star.fill" : "star")
            .font(.system(size: 30))
            .foregroundStyle(index <= stars ? Theme.yellow : Color.gray.opacity(0.4))
        }
      }
      .padding(.horizontal, 14)
      .frame(maxHeight: .infinity)
      .background(.white.opacity(0.9), in: .capsule)
    case .unwritten:
      Color.clear
    case .locked:
      LockMark(size: 32)
        .padding(.horizontal, 18)
        .frame(maxHeight: .infinity)
        .background(.white.opacity(0.9), in: .capsule)
    }
  }
}

/// ずかんの表紙（§3.3・D54）。本の表紙のような見出し。ステッカーを貼って、じぶんだけの ずかんにできる。
/// 貼る・はがす あいだ（`stickerMode`）は、貼ってあるステッカーを押すと はがれる。
/// 題は1つだけ（なまえがあれば「〇〇の ずかん」）。左上の「←」の分だけ、左をあける（D220）。
private struct ZukanCover: View {
  /// 表紙に貼ってあるステッカー（位置は、表紙の はばと高さに対する割合。左上が原点）。
  var stickers: [OwnedSticker]
  var stickerMode: Bool
  var onPeel: (OwnedSticker) -> Void

  /// 押して貼るときの場所（題と主人公に かさならない所を、順に使う）。
  static let spots: [(x: Double, y: Double)] = [
    (0.11, 0.27), (0.87, 0.24), (0.12, 0.74), (0.23, 0.50), (0.76, 0.22),
  ]

  private let store = ProgressStore.shared
  private static let side: CGFloat = 92

  /// 題。なまえが空なら「ずかん」。
  static func title(name: String?) -> String {
    let trimmed = name?.trimmingCharacters(in: .whitespaces) ?? ""
    return trimmed.isEmpty ? String(localized: "ずかん") : String(localized: "\(trimmed)の ずかん")
  }

  var body: some View {
    ZStack {
      // 本の表紙: あたたかい色の紙と、左の背。
      RoundedRectangle(cornerRadius: 36)
        .fill(
          LinearGradient(
            colors: [
              Color(red: 1, green: 0.84, blue: 0.52), Color(red: 0.99, green: 0.70, blue: 0.42),
            ],
            startPoint: .top, endPoint: .bottom))
      HStack(spacing: 0) {
        Rectangle().fill(Color(red: 0.86, green: 0.50, blue: 0.26)).frame(width: 34)
        Rectangle().fill(.white.opacity(0.45)).frame(width: 5)
        Spacer(minLength: 0)
      }
      .clipShape(.rect(cornerRadius: 36))
      .accessibilityHidden(true)
      HStack(spacing: 20) {
        Text(Self.title(name: store.currentProfile?.name))
          .font(.ui(46, bold: true))
          .foregroundStyle(.white)
          .lineLimit(2)
          .minimumScaleFactor(0.5)
          .shadow(color: Color(red: 0.6, green: 0.32, blue: 0.1).opacity(0.5), radius: 0, y: 4)
          .accessibilityAddTraits(.isHeader)
        MainCharacterArt(character: store.mainCharacter, size: 104, pose: .wave)
      }
      .padding(.leading, 64)
      .padding(.trailing, 24)
      GeometryReader { proxy in
        ForEach(stickers) { sticker in
          placed(sticker, in: proxy.size)
        }
      }
    }
    .frame(height: ZukanView.coverHeight)
    // 押せる物に見えないよう、影は付けない（D222）。
    .overlay(RoundedRectangle(cornerRadius: 36).stroke(.white.opacity(0.85), lineWidth: 6))
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("zukanCover")
  }

  @ViewBuilder
  private func placed(_ sticker: OwnedSticker, in size: CGSize) -> some View {
    if let place = sticker.placement {
      let half = Self.side / 2
      let x = min(max(CGFloat(place.x) * size.width, half), max(size.width - half, half))
      let y = min(max(CGFloat(place.y) * size.height, half), max(size.height - half, half))
      Button {
        onPeel(sticker)
      } label: {
        Image(StickerArt.assetName(sticker.sticker))
          .resizable().scaledToFit()
          .frame(width: Self.side, height: Self.side)
          .rotationEffect(.radians(Double(StickerArt.tilt(of: sticker.id))))
          .frame(width: StickerArt.minimumTarget, height: StickerArt.minimumTarget)
          .contentShape(.rect)
      }
      .buttonStyle(.childPress)
      // ふだんは押せない（まちがえて はがさないように）。貼る・はがす あいだ だけ、押すと はがれる。
      .allowsHitTesting(stickerMode)
      .position(x: x, y: y)
      .accessibilityLabel("ステッカー、\(StickerArt.name(sticker.sticker))")
      .accessibilityHint(stickerMode ? Text("おすと はがせる") : Text(verbatim: ""))
      .accessibilityIdentifier("coverSticker-\(sticker.sticker)")
      .transition(.scale.combined(with: .opacity))
    }
  }
}
