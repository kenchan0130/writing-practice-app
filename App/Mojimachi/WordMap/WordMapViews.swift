import ContentModel
import EntitlementKit
import PracticeKit
import SwiftUI

/// ことばの入口の3つの画面（まちの地図 → テーマ → ことばのカード。D53・D67・D101・D166）。
/// 出す場所・テーマ・ことばは、絵のあることばから決まる（`WordArt.index`）。

// MARK: - 見た目

/// 場所のカードの色。
enum PlaceStyle {
  private static let placeOfWord: [String: String] = {
    var map: [String: String] = [:]
    for theme in WordMap.themes {
      for word in theme.words where map[word] == nil { map[word] = theme.placeID }
    }
    return map
  }()

  /// そのことばの場所の色（しりとり・もじから さがす で、カードの色に使う。D220）。
  static func color(forWord word: String) -> Color {
    color(placeOfWord[EnglishWords.base(of: word)] ?? "")
  }

  static func color(_ id: String) -> Color {
    switch id {
    case "eki": Color(red: 0.80, green: 0.91, blue: 0.99)
    case "michi": Color(red: 0.89, green: 0.87, blue: 0.84)
    case "sora": Color(red: 0.76, green: 0.90, blue: 0.99)
    case "dobutsuen": Color(red: 1.0, green: 0.93, blue: 0.67)
    case "makiba": Color(red: 0.99, green: 0.84, blue: 0.78)
    case "mori": Color(red: 0.80, green: 0.93, blue: 0.74)
    case "ie": Color(red: 1.0, green: 0.87, blue: 0.70)
    case "umi": Color(red: 0.70, green: 0.88, blue: 0.97)
    case "kawa": Color(red: 0.78, green: 0.94, blue: 0.88)
    case "omise": Color(red: 1.0, green: 0.84, blue: 0.86)
    case "koen": Color(red: 0.90, green: 0.95, blue: 0.70)
    case "uchu": Color(red: 0.69, green: 0.70, blue: 0.93)
    default: Color(red: 1.0, green: 0.80, blue: 0.86)
    }
  }
}

/// 押すと沈む、大きなカードのボタン（`ChildPressStyle` と同じ手ざわり。D216）。
struct CardButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.childPress(configuration.isPressed)
  }
}

/// 絵と短い名前の大きなカード。
struct PictureCard: View {
  var asset: String
  var title: String
  var color: Color
  var size: CGFloat
  var font: Font
  /// 鍵のかかったことば（影絵と鍵の印。押すと「おねがい」。D93・D160）。
  var locked = false
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: 8) {
        Group {
          if locked {
            // ねむっている見た目（D220）: 絵は うすい色のまま。
            Image(asset).resizable().scaledToFit().sleepingPicture()
          } else {
            Image(asset).resizable().scaledToFit()
          }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
        Group {
          if locked {
            LockMark(size: 34)
          } else {
            Text(title)
              .font(font)
              .foregroundStyle(Theme.ink)
              .lineLimit(2)
              .minimumScaleFactor(0.6)
              .multilineTextAlignment(.center)
          }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .background(.white.opacity(0.9), in: .capsule)
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
      }
      .padding(.top, 14)
      .frame(width: size, height: size * 0.92)
      .background(color, in: .rect(cornerRadius: Theme.Radius.card))
      .overlay {
        RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(.white.opacity(0.8), lineWidth: 5)
      }
      .softShadow()
    }
    .buttonStyle(CardButtonStyle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(locked ? String(localized: "かぎの かかった ことば") : title)
    .accessibilityAddTraits(.isButton)
  }
}

/// 列の数と1枚の大きさを、画面の幅と枚数から決める。少ないときは大きく（`maxSize` まで）。
/// `height` があれば、1行におさまる大きさをこえない。
func cardLayout(count: Int, width: CGFloat, height: CGFloat? = nil, maxSize: CGFloat)
  -> (columns: Int, size: CGFloat)
{
  let spacing: CGFloat = 28
  let usable = width - 64
  let wide = width > 1000
  let columns: Int
  switch count {
  case ...1: columns = 1
  case 2: columns = 2
  case 3: columns = wide ? 3 : 2
  case 4: columns = wide ? 4 : 2
  default: columns = wide ? 4 : 3
  }
  var size = min(maxSize, (usable - spacing * CGFloat(columns - 1)) / CGFloat(columns))
  if let height, count <= columns {
    size = min(size, (height - 40) / 0.92)
  }
  return (columns, max(size, 170))
}

/// 場所の絵を、大きく うすく、下に敷く（場所に入った感じ。D220）。
struct PlaceBackdrop: View {
  var placeID: String

  var body: some View {
    Image("place-\(placeID)")
      .resizable().scaledToFit()
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
      .padding(.horizontal, 40)
      .padding(.bottom, 12)
      .opacity(0.2)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }
}

struct CardGrid<Item: Identifiable, Content: View>: View {
  var items: [Item]
  var columns: Int
  var size: CGFloat
  @ViewBuilder var content: (Item) -> Content

  var body: some View {
    LazyVGrid(
      columns: Array(repeating: GridItem(.fixed(size), spacing: 28), count: columns),
      spacing: 28
    ) {
      ForEach(items) { content($0) }
    }
  }
}

struct Heading: View {
  var text: String
  /// 左上の「←」と同じ段に置く（まちの地図・テーマ・ことばのカード。D210）。
  var besideBack = false
  var body: some View {
    Text(text)
      .font(.ui(40, bold: true))
      .foregroundStyle(Theme.ink)
      .multilineTextAlignment(.center)
      // 左上の「←」（104pt）と同じ段に置く。「←」と重ならないよう、左右をあける（D210）。
      .padding(.horizontal, besideBack ? 120 : 0)
      .padding(.top, besideBack ? 0 : 4)
      .frame(maxWidth: .infinity, minHeight: besideBack ? 104 : nil)
      .accessibilityAddTraits(.isHeader)
  }
}

// MARK: - まちの地図

/// 場所を選ぶ（まちの地図）。絵のあることばがある場所だけを出す。
/// しりとり・ずかんの入口は、下に、白い絵つきのカード2枚を並べる（色の塗りの帯はやめた。D220）。
/// 下の段は、場所のカードの列の下に入るので、4段目をおおわない。
struct PlacesView: View {
  var onSelect: (Place) -> Void
  /// 「しりとり」（D35・D166）。
  var onShiritori: () -> Void = {}
  /// しりとりが ねむっているか（何も買っていないあいだ。鍵の印を出し、押すと鍵のカード。D223）。
  var shiritoriLocked = false
  /// 「ずかん」（D181）。
  var onZukan: () -> Void = {}

  var body: some View {
    let places = WordArt.index.places(
      availability: WordAccess.availability(entitlements: PurchaseStore.shared.entitlements))
    // 見出しの段（「←」と同じ高さ）は、スクロールの外に固定する。カードが「←」の下を通らない。
    VStack(spacing: 0) {
      Heading(text: String(localized: "どこに いく？"), besideBack: true)
        .padding(.top, 12)
      GeometryReader { proxy in
        let layout = cardLayout(count: places.count, width: proxy.size.width, maxSize: 380)
        ScrollView {
          CardGrid(items: places, columns: layout.columns, size: layout.size) { place in
            PictureCard(
              asset: "place-\(place.id)", title: place.name, color: PlaceStyle.color(place.id),
              size: layout.size, font: .ui(34, bold: true)
            ) { onSelect(place) }
          }
          .frame(maxWidth: .infinity, alignment: .top)
          .padding(.vertical, 12)
          .padding(.bottom, 24)
        }
        .childScrollBar()
      }
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      HStack(spacing: 24) {
        EntranceCard(
          title: String(localized: "しりとり"), locked: shiritoriLocked, action: onShiritori
        ) {
          MainCharacterArt(
            character: ProgressStore.shared.mainCharacter, size: 84, pose: .wave)
        }
        EntranceCard(title: String(localized: "ずかん"), action: onZukan) {
          Image(systemName: "book.fill")
            .font(.system(size: 56, weight: .bold))
            .foregroundStyle(Theme.accent)
        }
      }
      .padding(.horizontal, 32)
      .padding(.vertical, 12)
      .frame(maxWidth: .infinity)
      .background(Theme.background.opacity(0.92))
    }
  }
}

/// ことばに出会う遊び（しりとり・ずかん）の入口。白いカードに絵と茶色の字（色の塗りは使わない。D216・D220）。
private struct EntranceCard<Art: View>: View {
  var title: String
  /// ねむっている（鍵の印を出す。D223）。
  var locked = false
  var action: () -> Void
  @ViewBuilder var art: () -> Art

  var body: some View {
    Button(action: action) {
      HStack(spacing: 16) {
        art().accessibilityHidden(true).opacity(locked ? 0.55 : 1)
        Text(title)
          .font(.ui(38, bold: true))
          .foregroundStyle(Theme.ink)
        if locked { LockMark(size: 34).accessibilityHidden(true) }
      }
      .frame(maxWidth: 420, minHeight: 112)
      .frame(maxWidth: .infinity)
      .background(.white, in: .rect(cornerRadius: Theme.Radius.card))
      .softShadow()
    }
    .buttonStyle(.childPress)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(title)
    .accessibilityAddTraits(.isButton)
  }
}

// MARK: - テーマ

/// テーマを選ぶ。絵は、そのテーマのことばの1つ。キャラクターのいえは2列（いえの なか・クローゼット。D67）。
struct ThemesView: View {
  var place: Place
  var onSelect: (WordTheme) -> Void

  var body: some View {
    let themes = WordArt.index.themes(
      in: place,
      availability: WordAccess.availability(entitlements: PurchaseStore.shared.entitlements))
    VStack(spacing: 0) {
      Heading(text: place.name, besideBack: true)
        .padding(.top, 12)
      GeometryReader { proxy in
        let layout = cardLayout(
          count: themes.count, width: proxy.size.width, height: proxy.size.height, maxSize: 380)
        ZStack {
          PlaceBackdrop(placeID: place.id)
          ScrollView {
            VStack(spacing: 24) {
              if themes.contains(where: { $0.row != nil }) {
                // 広い画面では、2列を横に並べて、スクロールしなくても見えるようにする。
                let wide = proxy.size.width > 1000
                let rows = HouseRow.allCases.filter { row in themes.contains { $0.row == row } }
                let groupWidth =
                  wide ? proxy.size.width / CGFloat(max(rows.count, 1)) : proxy.size.width
                let group = ForEach(rows, id: \.self) { row in
                  let inRow = themes.filter { $0.row == row }
                  VStack(spacing: 16) {
                    Text(row.name).font(.ui(30, bold: true)).foregroundStyle(Theme.inkSoft)
                    grid(
                      inRow, layout: cardLayout(count: inRow.count, width: groupWidth, maxSize: 320)
                    )
                  }
                  .frame(maxWidth: .infinity, alignment: .top)
                }
                if wide {
                  HStack(alignment: .top, spacing: 0) { group }
                } else {
                  VStack(spacing: 24) { group }
                }
              } else {
                grid(themes, layout: layout)
              }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(.vertical, 12)
            .padding(.bottom, 24)
          }
          .childScrollBar()
        }
      }
    }
  }

  private var availability: (String) -> WordAvailability {
    WordAccess.availability(entitlements: PurchaseStore.shared.entitlements)
  }

  private func grid(_ themes: [WordTheme], layout: (columns: Int, size: CGFloat))
    -> some View
  {
    CardGrid(items: themes, columns: layout.columns, size: layout.size) { theme in
      PictureCard(
        asset: WordArt.index.words(in: theme, availability: availability).first.map {
          WordArt.assetName(for: $0)
        } ?? "",
        title: theme.name, color: PlaceStyle.color(place.id), size: layout.size,
        font: .ui(25, bold: true)
      ) { onSelect(theme) }
    }
  }
}

// MARK: - ことばのカード

/// ことばを選ぶ。押すと、そのことばを書く画面へ（D101）。
/// 英語のことばがあるテーマには、「ABC」の旗を出す（D67・D92）。押すと、同じ絵の英語のことばに切り替わる。
/// 鍵のかかったことば（カタカナのことば・英語のことば）は影絵に鍵の印で、押すと「おねがい」（D93・D160）。
struct WordCardsView: View {
  var theme: WordTheme
  /// 英語のことばを出しているか（書く画面から戻っても残す）。
  @Binding var english: Bool
  var onSelect: (String) -> Void
  /// 鍵のかかったことばを押した（鍵の画面へ）。
  var onLocked: (LockTarget) -> Void = { _ in }
  private let purchases = PurchaseStore.shared

  private struct Word: Identifiable {
    var text: String
    var id: String { text }
  }

  var body: some View {
    let index = WordArt.index
    let hasEnglish = !index.englishWords(in: theme).isEmpty
    let showsEnglish = english && hasEnglish
    let entitlements = purchases.entitlements
    // 開いている → おためし → ねむっている（2枚まで。ひらがな・カタカナ合わせて。D223）。
    let availability = WordAccess.availability(entitlements: entitlements)
    let texts =
      showsEnglish
      ? index.englishWords(in: theme, availability: availability)
      : index.words(in: theme, availability: availability)
    let words = texts.map(Word.init)
    VStack(spacing: 0) {
      ZStack {
        Heading(text: theme.name, besideBack: true)
        if hasEnglish {
          HStack {
            Spacer()
            LanguageSwitch(english: showsEnglish) { english = $0 }
          }
        }
      }
      .padding(.top, 12)
      .padding(.horizontal, 24)
      GeometryReader { proxy in
        let layout = cardLayout(
          count: words.count, width: proxy.size.width, height: proxy.size.height,
          maxSize: words.count <= 4 ? 380 : 300)
        ZStack {
          PlaceBackdrop(placeID: theme.placeID)
          ScrollView {
            VStack(spacing: 24) {
              CardGrid(items: words, columns: layout.columns, size: layout.size) { word in
                let lock = WordAccess.lockTarget(of: word.text, entitlements: entitlements)
                PictureCard(
                  asset: WordArt.assetName(for: word.text), title: word.text,
                  color: PlaceStyle.color(theme.placeID), size: layout.size, font: .learning(40),
                  locked: lock != nil
                ) {
                  if let lock { onLocked(lock) } else { onSelect(word.text) }
                }
                .accessibilityIdentifier("wordCard-\(word.text)")
              }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(.vertical, 12)
            .padding(.bottom, 24)
            .padding(.horizontal, 24)
          }
          .childScrollBar()
        }
      }
    }
  }
}

/// 「あいう｜ABC」の切り替え（D67・D216）。だれでも押せる。英語のことばを出すか、日本語のことばを出すか。
private struct LanguageSwitch: View {
  var english: Bool
  var onSelect: (Bool) -> Void

  var body: some View {
    ChildSegmented(
      segments: [
        .init(id: false, title: "あいう", identifier: "languageJa"),
        .init(id: true, title: "ABC", identifier: "languageEn"),
      ],
      selection: english, onSelect: onSelect)
  }
}
