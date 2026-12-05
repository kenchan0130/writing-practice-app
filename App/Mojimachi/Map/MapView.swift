import ContentModel
import EntitlementKit
import RecordKit
import SwiftUI

extension KanaScript {
  /// 権利の決まり（EntitlementKit）での文字の種類。
  var entitlementScript: Script {
    switch self {
    case .hiragana: .hiragana
    case .katakana: .katakana
    case .abc: .abc
    }
  }

  var title: String {
    switch self {
    case .hiragana: String(localized: "ひらがな")
    case .katakana: String(localized: "カタカナ")
    case .abc: "ABC"
    }
  }
}

extension AbcTable.Page {
  /// 地図のページのつまみの名前（D180）。
  var title: String {
    switch self {
    case .upper: String(localized: "おおもじ")
    case .lower: String(localized: "こもじ")
    case .digits: String(localized: "すうじ")
    }
  }
}

/// 字1つの押せる大きさ。幅は列の数で決まり、高さは残りの高さに合わせて少し縦に伸ばす（D125・D215）。
struct MapCellSize {
  var width: Double
  var height: Double
}

/// 文字の地図で選んでいるページ。字のカードから戻っても残す。
struct MapSelection: Equatable {
  enum Page: String { case basic, extra }
  var script: KanaScript = .hiragana
  var page: Page = .basic
  /// 狭いときの「あ行〜な行」(0)・「は行〜わ行」(1)。
  var half = 0
  /// ABC のページ（おおもじ・こもじ・すうじ。D180）。
  var abcPage = AbcTable.Page.upper

  init(script: KanaScript = .hiragana) {
    self.script = script
  }

  /// その字があるページを開く。
  init(showing char: Character) {
    script = KanaTable.script(of: char) ?? .hiragana
    if let page = AbcTable.page(of: char) { abcPage = page }
  }
}

/// 文字の地図（D101・D125・D146）。壁の50音表と同じく、あ行を右に置いて字を並べ、押すと字のカードへ。
struct MapView: View {
  @Binding var selection: MapSelection
  /// 左上の「←」。字の種類のつまみと同じ行に置く（D215）。
  var backButton: AnyView = AnyView(EmptyView())
  var onSelect: (Character) -> Void
  /// 鍵のかかった字を押した（鍵の画面へ。D160）。
  var onLocked: (Script) -> Void = { _ in }
  /// おためしのことばのカードを押した（そのことばを書く画面へ。D92）。
  var onTrialWord: (String) -> Void = { _ in }
  private let store = ProgressStore.shared
  private let purchases = PurchaseStore.shared

  var body: some View {
    GeometryReader { proxy in
      // ABC は1段7字（D180）。
      let decision =
        selection.script == .abc
        ? MapLayout.decide(
          width: proxy.size.width, columns: AbcTable.lettersPerRow)
        : MapLayout.decide(width: proxy.size.width)
      VStack(spacing: 12) {
        // 「←」と字の種類のつまみを1行に。横に余裕があれば、ページのつまみも同じ行に並べる。
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 24) {
            backButton
            scriptSwitch
            Spacer(minLength: 0)
            pageSwitch
          }
          VStack(spacing: 12) {
            HStack(spacing: 24) {
              backButton
              scriptSwitch
              Spacer(minLength: 0)
            }
            pageSwitch
          }
        }
        .padding(.horizontal, 24)
        if selection.script != .abc && selection.page == .basic && decision.split {
          halfSwitch
        }
        // 残りの高さに表を入れる。入りきらないときは、自然に縦に送れる。
        GeometryReader { area in
          let cell = fittedCell(decision: decision, height: area.size.height)
          ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
              grid(decision: decision, cell: cell)
              if let word = trialWord {
                TrialWordCard(word: word) { onTrialWord(word) }
              }
              Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: area.size.height)
          }
          .scrollBounceBehavior(.basedOnSize)
        }
      }
      .padding(.horizontal, MapLayout.edge)
      .padding(.top, 12)
      .padding(.bottom, 16)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  /// 残りの高さに表が収まる字の大きさ。幅から決めた大きさより大きくはしない。収まらないとき（1.5cm 角より小さくなるとき）は 1.5cm 角のまま、縦に送る（D125）。
  private func fittedCell(decision: MapLayout.Decision, height: Double) -> MapCellSize {
    let gap = MapLayout.gap
    var rows = 0.0
    var extra = 2 * 16.0 + 12
    if trialWord != nil { extra += TrialWordCard.height + 16 }
    if selection.script == .abc {
      rows = Double(AbcTable.grid(selection.abcPage).cells.count)
    } else {
      switch selection.page {
      case .basic:
        let grid =
          decision.split
          ? KanaTable.halves(selection.script)[min(selection.half, 1)]
          : KanaTable.main(selection.script)
        rows = Double(grid.cells.count)
        extra += 28 + gap
      case .extra:
        let small = KanaTable.small(selection.script)
        let wraps = decision.split || small.columnCount > 9
        rows = Double(KanaTable.dakuon(selection.script).cells.count) + (wraps ? 2 : 1)
        extra += 28 + gap + 24 + 4
      }
    }
    let byHeight = (height - extra - gap * (rows - 1)) / rows
    // 幅は列で決まる。高さは余った分だけ、幅の1.7倍まで伸ばす。
    let h = max(MapLayout.minCell, min(decision.cell * 1.7, byHeight))
    let w = decision.cell
    return MapCellSize(width: w, height: byHeight >= w ? h : max(MapLayout.minCell, byHeight))
  }

  // MARK: - つまみ（2cm 角以上。D101）

  private var scriptSwitch: some View {
    HStack(spacing: 16) {
      ForEach(KanaScript.allCases, id: \.self) { script in
        MapSwitchButton(title: script.title, selected: selection.script == script) {
          selection = MapSelection(script: script)
        }
      }
    }
  }

  @ViewBuilder
  private var pageSwitch: some View {
    if selection.script == .abc { abcPageSwitch } else { kanaPageSwitch }
  }

  /// ABC のページ（おおもじ・こもじ・すうじ。D180）。
  private var abcPageSwitch: some View {
    HStack(spacing: 16) {
      ForEach(AbcTable.Page.allCases, id: \.self) { page in
        MapSwitchButton(title: page.title, selected: selection.abcPage == page, small: true) {
          selection.abcPage = page
        }
      }
    }
  }

  private var kanaPageSwitch: some View {
    HStack(spacing: 16) {
      MapSwitchButton(title: "あいうえお", selected: selection.page == .basic, small: true) {
        selection.page = .basic
      }
      MapSwitchButton(
        title: String(localized: "にごる・ちいさい"), selected: selection.page == .extra, small: true
      ) {
        selection.page = .extra
      }
    }
  }

  private var halfSwitch: some View {
    HStack(spacing: 16) {
      MapSwitchButton(title: "あ〜な", selected: selection.half == 0, small: true) {
        selection.half = 0
      }
      MapSwitchButton(title: "は〜わ", selected: selection.half == 1, small: true) {
        selection.half = 1
      }
    }
  }

  // MARK: - 表

  @ViewBuilder
  private func grid(decision: MapLayout.Decision, cell: MapCellSize) -> some View {
    if selection.script == .abc {
      abcGridView(AbcTable.grid(selection.abcPage), cell: cell)
    } else {
      kanaGrid(decision: decision, cell: cell)
    }
  }

  /// アルファベットと数字の表（D180）。左から右に読む。
  private func abcGridView(_ grid: KanaGrid, cell: MapCellSize) -> some View {
    VStack(spacing: MapLayout.gap) {
      ForEach(Array(grid.cells.enumerated()), id: \.offset) { _, row in
        HStack(spacing: MapLayout.gap) {
          ForEach(Array(row.enumerated()), id: \.offset) { _, char in
            if let char {
              MapCell(
                char: char, size: cell, locked: isLocked(char)
              ) { tapped(char) }
            } else {
              Color.clear.frame(width: cell.width, height: cell.height)
            }
          }
        }
      }
    }
  }

  @ViewBuilder
  private func kanaGrid(decision: MapLayout.Decision, cell: MapCellSize) -> some View {
    switch selection.page {
    case .basic:
      let halves = KanaTable.halves(selection.script)
      if decision.split {
        gridView(halves[min(selection.half, 1)], cell: cell)
      } else {
        gridView(KanaTable.main(selection.script), cell: cell)
      }
    case .extra:
      VStack(spacing: 24) {
        gridView(KanaTable.dakuon(selection.script), cell: cell)
        gridView(
          KanaTable.small(selection.script), cell: cell,
          wraps: decision.split || KanaTable.small(selection.script).columnCount > 9)
      }
    }
  }

  private func gridView(_ grid: KanaGrid, cell: MapCellSize, wraps: Bool = false) -> some View {
    let columns = grid.columnCount
    let rows = wraps ? grid.wrappedRightToLeft(perRow: 6).cells : grid.cells
    return VStack(spacing: MapLayout.gap) {
      ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
        HStack(spacing: MapLayout.gap) {
          ForEach(Array(row.enumerated()), id: \.offset) { _, char in
            if let char {
              MapCell(
                char: char, size: cell, locked: isLocked(char)
              ) { tapped(char) }
            } else {
              Color.clear.frame(width: cell.width, height: cell.height)
            }
          }
        }
      }
    }
    .frame(minWidth: Double(columns) * cell.width)
  }

  /// 文字の地図のその文字のページに置く、おためしのことば（バス・cat）。持っていない文字だけ（D92）。
  /// パックを買ったあとは、テーマの中で書けるので、カードはいらない。子どもには「おためし」と見せない（D90）。
  private var trialWord: String? {
    let script = selection.script.entitlementScript
    guard !purchases.entitlements.isUnlocked(script), let word = Trial.word(for: script),
      WordArt.hasArt(word)
    else { return nil }
    // cat は、小文字のページだけ（おおもじ・すうじには出さない。D92）。
    if script == .abc, selection.abcPage != .lower { return nil }
    return word
  }

  /// 鍵がかかっているか。おためしの字は開いている（D90・D94）。
  private func isLocked(_ char: Character) -> Bool {
    !purchases.entitlements.canWrite(char, in: selection.script.entitlementScript)
  }

  private func tapped(_ char: Character) {
    if isLocked(char) {
      onLocked(selection.script.entitlementScript)
    } else {
      onSelect(char)
    }
  }

}

/// 字1つ。押せる大きさは `size`（幅・高さとも 1.5cm 以上。D125）。見た目は少し内側に描いて間を広く見せる。
private struct MapCell: View {
  var char: Character
  var size: MapCellSize
  var locked: Bool
  var action: () -> Void

  private static let smallKana: Set<Character> = Set("ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ")
  private var isSmallKana: Bool { Self.smallKana.contains(char) }

  var body: some View {
    Button(action: action) {
      // 小さい字（ゃ・っ など）は、字を小さくして左下に寄せ、ふつうの字と見分けられるようにする。
      Text(String(char))
        .font(.learning(min(size.width, size.height) * (isSmallKana ? 0.36 : 0.5) * 1.1))
        .foregroundStyle(locked ? Theme.inkSoft : Theme.ink)
        .frame(
          width: size.width - 8, height: size.height - 8,
          alignment: isSmallKana ? .bottomLeading : .center
        )
        .padding(
          isSmallKana ? EdgeInsets(top: 0, leading: 10, bottom: 8, trailing: 0) : EdgeInsets()
        )
        .background(Color.white.opacity(0.75), in: .rect(cornerRadius: Theme.Radius.cell))
        .overlay(alignment: .topTrailing) { badge }
        .frame(width: size.width, height: size.height)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(String(char))
    .accessibilityValue(locked ? String(localized: "ロックされています") : "")
  }

  @ViewBuilder
  private var badge: some View {
    if locked {
      Image(systemName: "lock.fill")
        .font(.system(size: size.width * 0.22))
        .foregroundStyle(Theme.inkSoft)
        .padding(6)
    }
  }
}

/// ページの切り替えのつまみ（高さ 104pt。D101）。
private struct MapSwitchButton: View {
  var title: String
  var selected: Bool
  var small = false
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(.ui(small ? 28 : 32, bold: true))
        .foregroundStyle(selected ? Color.white : Theme.ink)
        .padding(.horizontal, 24)
        .frame(minWidth: 104, minHeight: 104)
        .background(
          selected ? Theme.accent : Color.white.opacity(0.8), in: .rect(cornerRadius: 28)
        )
        .softShadow()
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

/// 文字の地図のページに置く、おためしのことばのカード（D92）。絵とことばを見せて、押すとすぐ書ける。
/// 子どもには「おためし」とは見せない（D90）。
private struct TrialWordCard: View {
  var word: String
  var action: () -> Void
  static let height = 120.0

  var body: some View {
    Button {
      SoundPlayer.shared.play(.tap)
      action()
    } label: {
      HStack(spacing: 20) {
        Image(WordArt.assetName(for: word)).resizable().scaledToFit()
          .frame(width: 96, height: 96)
          .accessibilityHidden(true)
        Text(word).font(.learning(44)).foregroundStyle(Theme.ink)
        Image(systemName: "pencil.line").font(.system(size: 36, weight: .bold))
          .foregroundStyle(Theme.accent)
      }
      .padding(.horizontal, 28)
      .frame(minWidth: 320, minHeight: Self.height)
      .background(.white, in: .rect(cornerRadius: Theme.Radius.card))
      .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(Theme.accent, lineWidth: 4))
      .softShadow()
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(word)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("trialWordCard")
  }
}
