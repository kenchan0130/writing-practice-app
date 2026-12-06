import ContentModel
import EntitlementKit
import JudgeKit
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
  var onSelect: (Character) -> Void
  /// 鍵のかかった字を押した（鍵の画面へ。D160）。
  var onLocked: (Script) -> Void = { _ in }
  /// おためしのことばのカードを押した（そのことばを書く画面へ。D92）。
  var onTrialWord: (String) -> Void = { _ in }
  private let store = ProgressStore.shared
  private let purchases = PurchaseStore.shared
  /// いま ごほうびを見せている行の先頭の字（D232）。
  @State private var celebratedHead: Character?
  @State private var celebrationStart = Date()

  /// はなまるをもらった字の ID と、その表で使う目印（D232）。1回の描画で1度だけ計算する。
  private struct Marks {
    var earned: Set<String>
    var rowHeads: Set<Character>
    var next: Character?
  }

  private func marks() -> Marks {
    let script = selection.script
    let earned = store.mastered
    func done(_ char: Character) -> Bool {
      KanaTable.characterID(char, script: script).map(earned.contains) ?? false
    }
    let rows = KanaTable.rows(script)
    var heads: Set<Character> = []
    if script != .abc {
      for row in rows where !row.characters.isEmpty && row.characters.allSatisfy(done) {
        heads.insert(row.head)
      }
    }
    // 次に練習する字: おすすめ順（§4.1）で、まだ はなまるでなく、鍵のかかっていない最初の字（D232）。
    let next = KanaTable.recommendedOrder(script).first { !done($0) && !isLocked($0) }
    return Marks(earned: earned, rowHeads: heads, next: next)
  }

  /// 行がぜんぶ はなまるになったら、1度だけ ごほうび（まちの物は出さない。D232）。
  private func celebrateNewRows() {
    let heads = marks().rowHeads
    let key = "celebratedRows.\(store.currentProfileID.uuidString).\(selection.script.rawValue)"
    let known = Set((UserDefaults.standard.stringArray(forKey: key) ?? []).compactMap(\.first))
    let fresh = heads.subtracting(known)
    guard let head = fresh.sorted().first else { return }
    UserDefaults.standard.set(Array(heads.union(known)).map(String.init), forKey: key)
    celebrationStart = Date()
    celebratedHead = head
    SoundPlayer.shared.play(.sparkle)
    Task {
      try? await Task.sleep(for: .seconds(3))
      if celebratedHead == head { celebratedHead = nil }
    }
  }

  var body: some View {
    mapBody
      .overlay { rowCelebration }
      .onAppear { celebrateNewRows() }
      .onChange(of: selection.script) { _, _ in celebrateNewRows() }
  }

  @ViewBuilder
  private var rowCelebration: some View {
    if let head = celebratedHead {
      TimelineView(.animation) { timeline in
        let t = timeline.date.timeIntervalSince(celebrationStart)
        ZStack {
          Confetti(time: t).frame(width: 700, height: 700)
          Text("「\(String(head))」の ぎょう ぜんぶ はなまる！")
            .font(.ui(36, bold: true)).foregroundStyle(Theme.ink)
            .padding(.horizontal, 28).padding(.vertical, 18)
            .background(.white, in: .capsule).softShadow()
        }
      }
      .allowsHitTesting(false)
      .transition(.opacity)
      .accessibilityIdentifier("rowCelebration")
    }
  }

  private var mapBody: some View {
    GeometryReader { proxy in
      // ABC は1段7字（D180）。
      let columns = selection.script == .abc ? AbcTable.lettersPerRow : 10
      let decision =
        selection.script == .abc
        ? MapLayout.decide(width: proxy.size.width, columns: AbcTable.lettersPerRow)
        : MapLayout.decide(width: proxy.size.width)
      // 「←」と字の種類・ページのつまみが1行に入るときは1行（D218）。入らないときは、ページのつまみを表のすぐ上に。
      let oneRow = proxy.size.width >= 1040
      VStack(spacing: 12) {
        HStack(spacing: 24) {
          backSlot
          scriptSwitch
          Spacer(minLength: 0)
          if oneRow { pageSwitch }
        }
        .padding(.horizontal, 24)
        // 残りの高さに表を入れる。正方形のマスで、大きさは幅からと高さからの小さい方。
        // 表（とおためしのことば）は、残りの場所のまん中に置く（D218）。
        GeometryReader { area in
          let cell = fittedCell(
            decision: decision, columns: columns, size: area.size, abovePage: !oneRow)
          ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
              if !oneRow { pageSwitch }
              if selection.script != .abc && selection.page == .basic && decision.split {
                halfSwitch
              }
              grid(decision: decision, cell: cell)
              if let word = trialWord {
                // ひらいている字で書ける ことばだと分かるよう、表のすぐ下に、ひとことを添える。
                VStack(spacing: 8) {
                  Text("この もじで かこう").font(.ui(24, bold: true)).foregroundStyle(Theme.inkSoft)
                  TrialWordCard(word: word) { onTrialWord(word) }
                }
              }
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

  /// 正方形のマスの大きさ。幅から決めた大きさと、残りの高さから決めた大きさの、小さい方。
  /// 1.5cm 角より小さくなるときは、1.5cm 角のまま、縦に送る（D125）。
  private func fittedCell(
    decision: MapLayout.Decision, columns: Int, size: CGSize, abovePage: Bool
  ) -> MapCellSize {
    let gap = MapLayout.gap
    var rows = 0.0
    var extra = 16.0  // 上下のすきま
    var stacked = 0.0  // 表の上下に重なる部品の数（すきま 16 を足す）
    if trialWord != nil {
      extra += TrialWordCard.height
      stacked += 1
    }
    if abovePage {
      extra += 104
      stacked += 1
    }
    var cols = Double(columns)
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
        if decision.split {
          extra += 104
          stacked += 1
          cols = 5
        }
      case .extra:
        let small = KanaTable.small(selection.script)
        let wraps = decision.split || small.columnCount > 9
        rows = Double(KanaTable.dakuon(selection.script).cells.count) + (wraps ? 2 : 1)
        extra += 24  // 2つの表の間
        if decision.split { cols = 5 }
      }
    }
    extra += stacked * 16
    let byWidth = (size.width - 2 * MapLayout.edge - gap * (cols - 1)) / cols
    let byHeight = (size.height - extra - gap * (rows - 1)) / rows
    let side = max(MapLayout.minCell, min(byWidth, byHeight))
    return MapCellSize(width: side, height: side)
  }

  // MARK: - つまみ（2cm 角以上。D101）

  /// 左上の「←」（ContentView が重ねる）のぶんのあき。字の種類のつまみと同じ行に置く（D215・D216）。
  private var backSlot: some View {
    Color.clear.frame(width: BackButton.size, height: BackButton.size)
  }

  private var scriptSwitch: some View {
    ChildSegmented(
      segments: KanaScript.allCases.map { .init(id: $0, title: $0.title) },
      selection: selection.script
    ) { script in
      selection = MapSelection(script: script)
    }
  }

  @ViewBuilder
  private var pageSwitch: some View {
    if selection.script == .abc { abcPageSwitch } else { kanaPageSwitch }
  }

  /// ABC のページ（おおもじ・こもじ・すうじ。D180）。
  private var abcPageSwitch: some View {
    ChildSegmented(
      segments: AbcTable.Page.allCases.map { .init(id: $0, title: $0.title) },
      selection: selection.abcPage, small: true
    ) { page in
      selection.abcPage = page
    }
  }

  private var kanaPageSwitch: some View {
    ChildSegmented(
      segments: [
        .init(id: MapSelection.Page.basic, title: String(localized: "あいうえお")),
        .init(id: MapSelection.Page.extra, title: String(localized: "にごる・ちいさい")),
      ],
      selection: selection.page, small: true
    ) { page in
      selection.page = page
    }
  }

  private var halfSwitch: some View {
    ChildSegmented(
      segments: [
        .init(id: 0, title: String(localized: "あ〜な")),
        .init(id: 1, title: String(localized: "は〜わ")),
      ],
      selection: selection.half, small: true
    ) { half in
      selection.half = half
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
    let marks = marks()
    return VStack(spacing: MapLayout.gap) {
      ForEach(Array(grid.cells.enumerated()), id: \.offset) { _, row in
        HStack(spacing: MapLayout.gap) {
          ForEach(Array(row.enumerated()), id: \.offset) { _, char in
            if let char {
              MapCell(
                char: char, size: cell, locked: isLocked(char),
                hanamaru: hanamaru(char, marks), rowFlower: marks.rowHeads.contains(char),
                isNext: marks.next == char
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
    let marks = marks()
    let columns = grid.columnCount
    let rows = wraps ? grid.wrappedRightToLeft(perRow: 6).cells : grid.cells
    return VStack(spacing: MapLayout.gap) {
      ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
        HStack(spacing: MapLayout.gap) {
          ForEach(Array(row.enumerated()), id: \.offset) { _, char in
            if let char {
              MapCell(
                char: char, size: cell, locked: isLocked(char),
                hanamaru: hanamaru(char, marks), rowFlower: marks.rowHeads.contains(char),
                isNext: marks.next == char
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

  private func hanamaru(_ char: Character, _ marks: Marks) -> Bool {
    KanaTable.characterID(char, script: selection.script).map(marks.earned.contains) ?? false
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
  /// はなまるをもらった字は、すみに小さな赤い はなまる（D232）。
  var hanamaru = false
  /// 行がぜんぶ はなまるになった行の先頭の字には、花を付ける（D232）。
  var rowFlower = false
  /// 次に練習する字は、そっと はねる（D232）。
  var isNext = false
  var action: () -> Void

  @State private var bounce: CGFloat = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let smallKana: Set<Character> = Set("ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ")
  private var isSmallKana: Bool { Self.smallKana.contains(char) }

  var body: some View {
    Button(action: action) {
      // 小さい字（ゃ・っ など）は、字を小さくして左下に寄せ、ふつうの字と見分けられるようにする。
      Text(String(char))
        .learningCentered(min(size.width, size.height) * (isSmallKana ? 0.36 : 0.5) * 1.1)
        .foregroundStyle(locked ? Theme.inkSoft : Theme.ink)
        .frame(
          width: size.width - 8, height: size.height - 8,
          alignment: isSmallKana ? .bottomLeading : .center
        )
        .padding(
          isSmallKana ? EdgeInsets(top: 0, leading: 10, bottom: 8, trailing: 0) : EdgeInsets()
        )
        // 鍵のかかった字は、鍵の絵をマスごとに付けず、うすくするだけ（D218）。
        .background(
          Color.white.opacity(locked ? 0.3 : 0.9), in: .rect(cornerRadius: Theme.Radius.cell)
        )
        .opacity(locked ? 0.6 : 1)
        .overlay(alignment: .topTrailing) {
          if hanamaru {
            RedPenMark(rating: .hanamaru, t: 10, side: min(size.width, size.height) * 0.4)
              .padding(2).allowsHitTesting(false)
          }
        }
        .overlay(alignment: .topLeading) {
          if rowFlower { RowFlower().frame(width: 30, height: 30).allowsHitTesting(false) }
        }
        .frame(width: size.width, height: size.height)
        .offset(y: bounce)
        .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .onAppear { startBounce() }
    .onChange(of: isNext) { _, _ in startBounce() }
    .accessibilityLabel(String(char))
    .accessibilityValue(
      locked ? String(localized: "ロックされています") : (hanamaru ? "はなまる" : (isNext ? "つぎ" : ""))
    )
  }

  /// 次に練習する字は、ゆっくり はねる。動きを減らす設定と UI テストのときは動かさない。
  private func startBounce() {
    guard isNext, !reduceMotion, !UITesting.isOn else {
      bounce = 0
      return
    }
    withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) { bounce = -8 }
  }
}

/// 行の先頭の字に付く、小さな花（その行がぜんぶ はなまる。D232）。
private struct RowFlower: View {
  var body: some View {
    ZStack {
      ForEach(0..<5, id: \.self) { petal in
        Circle().fill(Theme.pink).frame(width: 11, height: 11)
          .offset(y: -8).rotationEffect(.degrees(Double(petal) * 72))
      }
      Circle().fill(Theme.yellow).frame(width: 10, height: 10)
    }
    .accessibilityHidden(true)
  }
}

/// 文字の地図のページに置く、おためしのことばのカード（D92）。絵とことばを見せて、押すとすぐ書ける。
/// 子どもには「おためし」とは見せない（D90）。
private struct TrialWordCard: View {
  var word: String
  var action: () -> Void
  static let height = 120.0 + 32

  var body: some View {
    Button(action: action) {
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
      .softShadow()
    }
    .buttonStyle(.childPress)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(word)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("trialWordCard")
  }
}
