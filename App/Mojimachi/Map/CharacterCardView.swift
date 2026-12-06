import ContentModel
import EntitlementKit
import SwiftUI

/// 字のカード（D101）。「かく」の大きなボタンと、その字のことばカード。
struct CharacterCardView: View {
  var char: Character
  var onWrite: () -> Void
  var onWord: (String) -> Void
  /// 「ことばを さがす」（もじから さがす。D181）。
  var onSearch: () -> Void = {}
  /// 鍵のかかったことばを押した（鍵の画面へ。D93・D160）。
  var onLocked: (EntitlementKit.Script) -> Void = { _ in }

  /// その字を「書けた」か（なぞって かけた以上）。書けた字だけ、ことばを さがせる。
  private var canSearch: Bool {
    // 数字には、はじまることばがない（D199）。
    guard AbcTable.page(of: char) != .digits, let script = KanaTable.script(of: char),
      let id = KanaTable.characterID(char, script: script)
    else { return false }
    return ProgressStore.shared.log.canWrite(characterID: id)
  }

  /// その字を含むことば。アルファベットは英語のことば（大文字も小文字も同じ字として探す。D199）。
  /// 開いていることばを先に、鍵のことばは影絵で2枚まで（D93）。
  private var words: [(item: WordArt.Item, script: EntitlementKit.Script?)] {
    let texts: [String]
    if KanaTable.script(of: char) == .abc {
      let lower = Character(char.lowercased())
      texts = EnglishWords.all.map(\.text).filter { $0.contains(lower) }
    } else {
      texts = WordCatalog.words(containing: char).map(\.text)
    }
    let entitlements = PurchaseStore.shared.entitlements
    return WordSearch.arranged(
      texts.filter(WordArt.hasArt),
      isLocked: { WordAccess.lockedScript(of: $0, entitlements: entitlements) != nil }
    ).compactMap { result in
      WordArt.item(named: result.word).map {
        ($0, WordAccess.lockedScript(of: result.word, entitlements: entitlements))
      }
    }
  }

  var body: some View {
    GeometryReader { proxy in
      if proxy.size.width > proxy.size.height {
        landscape(proxy.size)
      } else {
        portrait(proxy.size)
      }
    }
    .belowBackButton()
  }

  // MARK: - 横向き: 左に紙、右に「かく」とことば（2列の格子）

  private func landscape(_ size: CGSize) -> some View {
    let side = min(size.height - 24, size.width * 0.44)
    return HStack(alignment: .top, spacing: 32) {
      paper(side: side)
      VStack(alignment: .leading, spacing: 20) {
        writeButton
        if hasWordSection {
          wordHeader
          // ことばの格子は、この枠の中だけで動かす（枠の外に はみ出すと、「かく」や見出しの上を カードが すべって見える。D222）。
          // 影が切れないよう、中に すきまを あける。
          ScrollView {
            LazyVGrid(
              columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16
            ) { wordCards(width: nil) }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .padding(.trailing, ChildScrollBar.width + 8)
          }
          .childScrollBar(top: 10, bottom: 10)
        } else {
          Spacer(minLength: 0)
        }
      }
      .frame(maxHeight: .infinity, alignment: .top)
    }
    .padding(.horizontal, 40)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }

  // MARK: - 縦向き: 紙 → 「かく」 → ことば（2段の格子）

  private func portrait(_ size: CGSize) -> some View {
    let side = min(size.width - 96, size.height * 0.42)
    return VStack(spacing: 20) {
      paper(side: side)
      writeButton.padding(.horizontal, 48)
      if hasWordSection {
        wordHeader.padding(.horizontal, 48)
        ScrollView(.horizontal, showsIndicators: false) {
          LazyHGrid(
            rows: Array(repeating: GridItem(.fixed(170), spacing: 16), count: 2), spacing: 16
          ) { wordCards(width: 176) }
          .padding(.horizontal, 48)
        }
        .scrollClipDisabled()
        .frame(height: 170 * 2 + 16)
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var hasWordSection: Bool { !words.isEmpty || canSearch }

  /// 紙。字を大きく見せる。押すと書く画面へ（「かく」と同じ）。オレンジの枠は書く紙だけなので、付けない。
  private func paper(side: CGFloat) -> some View {
    Button(action: onWrite) {
      Text(String(char))
        .learningCentered(side * 0.66)
        .foregroundStyle(Theme.ink)
        .frame(width: side, height: side)
        .background(Theme.paper, in: .rect(cornerRadius: Theme.Radius.paper))
        .overlay(alignment: .bottomTrailing) {
          Image(systemName: "pencil.line").font(.system(size: 36, weight: .bold))
            .foregroundStyle(Theme.inkSoft).padding(24)
        }
        .softShadow()
    }
    .buttonStyle(.childPress)
    .accessibilityLabel(String(char))
    .accessibilityIdentifier("cardPaper")
  }

  /// 「かく」。この画面で色がつく、進むボタン。
  private var writeButton: some View {
    Button(action: onWrite) {
      Label("かく", systemImage: "pencil.line")
        .font(.ui(48, bold: true))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(Theme.green, in: .rect(cornerRadius: Theme.Radius.button))
        .softShadow()
    }
    .buttonStyle(.childPress)
  }

  @ViewBuilder
  private func wordCards(width: CGFloat?) -> some View {
    ForEach(words, id: \.item.entry.text) { entry in
      WordCard(item: entry.item, locked: entry.script != nil, width: width) {
        if let script = entry.script { onLocked(script) } else { onWord(entry.item.entry.text) }
      }
    }
  }

  /// 「ことばを さがす」（もじから さがす。D181）。ことばの列の見出しの右に、いつも見える形で置く（D218）。
  /// 列の最後に置くと、ことばが多い字では画面の外になって気づかれないため。
  @ViewBuilder
  private var moreButton: some View {
    if canSearch {
      Button(action: onSearch) {
        Label("もっと みる", systemImage: "magnifyingglass")
          .font(.ui(26, bold: true))
          .foregroundStyle(Theme.ink)
          .padding(.horizontal, 28)
          .frame(minHeight: 104)
          .background(.white, in: .capsule)
          .softShadow()
      }
      .buttonStyle(.childPress)
      .accessibilityIdentifier("searchWords")
    }
  }

  /// 見出しと「もっと みる」。
  private var wordHeader: some View {
    HStack(spacing: 16) {
      Text("この もじの ことば").font(.ui(28, bold: true)).foregroundStyle(Theme.inkSoft)
      Spacer(minLength: 0)
      moreButton
    }
  }
}

private struct WordCard: View {
  var item: WordArt.Item
  var locked = false
  var width: CGFloat?
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: 8) {
        // 鍵の見た目（D220・D222）: 鍵のことばは、絵を うすい色のまま見せて「zzz」の印を付ける。
        Group {
          if locked {
            Image(WordArt.assetName(item)).resizable().scaledToFit().sleepingPicture()
          } else {
            Image(WordArt.assetName(item)).resizable().scaledToFit()
          }
        }
        .frame(height: 96)
        .accessibilityHidden(true)
        if locked {
          LockMark(size: 30).frame(height: 38)
        } else {
          Text(item.entry.text).font(.learning(30)).foregroundStyle(Theme.ink)
            .lineLimit(1).minimumScaleFactor(0.6)
        }
      }
      .padding(.horizontal, 8)
      // 縦向きの横に流れる格子は、カードの幅を そろえる（ことばの長さで幅が変わると、2段の列が ずれて見える。D222）。
      .frame(minWidth: width, maxWidth: width ?? .infinity, minHeight: 170)
      .background(Color(item.color).opacity(0.12), in: .rect(cornerRadius: Theme.Radius.card))
      .softShadow()
    }
    .buttonStyle(.childPress)
    .accessibilityLabel(locked ? String(localized: "かぎの かかった ことば") : item.entry.text)
  }
}
