/// 文字の地図の並べ方（D101・D125・D146）。画面に頼らない。
/// 壁に貼る50音表と同じ向き。表は行が「あいうえお」の段（上から下）。
/// 列は「あ行」が一番右で、右から左へ「あかさたなはまやらわ」。つまり `cells[行][0]` が見た目の一番左（わ行）。
/// 字のない所は nil。
/// `abc` は、アルファベットと数字（D180）。かなではないが、地図・書く画面・記録で同じ扱いにするため、ここに入れる。
public enum KanaScript: String, Sendable, Hashable, CaseIterable {
  case hiragana
  case katakana
  case abc

  /// かな（50音表で並べる文字）。
  public static let kana: [KanaScript] = [.hiragana, .katakana]

  /// 文字のデータの ID の頭（例: `hira`）。
  public var packPrefix: String {
    switch self {
    case .hiragana: "hira"
    case .katakana: "kata"
    case .abc: "abc"
    }
  }
}

/// 字の並びの表。
public struct KanaGrid: Sendable, Hashable {
  /// `cells[行][列]`。
  public let cells: [[Character?]]

  public init(cells: [[Character?]]) { self.cells = cells }

  public var rowCount: Int { cells.count }
  public var columnCount: Int { cells.first?.count ?? 0 }
  /// 字がある所だけを、上の行から、左の列から右の列の順に並べる（見た目の順）。
  public var characters: [Character] { cells.flatMap { $0 }.compactMap { $0 } }

  /// 列の範囲だけを取り出す。
  public func columns(_ range: Range<Int>) -> KanaGrid {
    KanaGrid(cells: cells.map { Array($0[range]) })
  }

  /// 1段の表を、右から左へ読む向きのまま `perRow` 字ずつの段に折り返す（D146）。
  /// 先頭の字が右上。足りない所は左側が nil になる。
  public func wrappedRightToLeft(perRow: Int) -> KanaGrid {
    let logical = Array((cells.first ?? []).reversed())
    let rows = stride(from: 0, to: logical.count, by: perRow).map { start in
      let chunk = Array(logical[start..<min(start + perRow, logical.count)])
      return Array(repeating: nil, count: perRow - chunk.count) + Array(chunk.reversed())
    }
    return KanaGrid(cells: rows)
  }
}

public enum KanaTable {
  /// 50音表（10列×5段。あ行が右。D146）。や行は「い・え」、わ行は「い・え」が空き、「ん」はわ行の「う」の段に置く。
  public static func main(_ script: KanaScript) -> KanaGrid {
    let columns: [[Character?]] =
      switch script {
      case .hiragana:
        [
          ["あ", "い", "う", "え", "お"], ["か", "き", "く", "け", "こ"], ["さ", "し", "す", "せ", "そ"],
          ["た", "ち", "つ", "て", "と"], ["な", "に", "ぬ", "ね", "の"], ["は", "ひ", "ふ", "へ", "ほ"],
          ["ま", "み", "む", "め", "も"], ["や", nil, "ゆ", nil, "よ"], ["ら", "り", "る", "れ", "ろ"],
          ["わ", nil, "ん", nil, "を"],
        ]
      case .katakana:
        [
          ["ア", "イ", "ウ", "エ", "オ"], ["カ", "キ", "ク", "ケ", "コ"], ["サ", "シ", "ス", "セ", "ソ"],
          ["タ", "チ", "ツ", "テ", "ト"], ["ナ", "ニ", "ヌ", "ネ", "ノ"], ["ハ", "ヒ", "フ", "ヘ", "ホ"],
          ["マ", "ミ", "ム", "メ", "モ"], ["ヤ", nil, "ユ", nil, "ヨ"], ["ラ", "リ", "ル", "レ", "ロ"],
          ["ワ", nil, "ン", nil, "ヲ"],
        ]
      case .abc: []
      }
    return transposed(columns)
  }

  /// 「あ行〜な行」と「は行〜わ行」の2つに分けた表（D125。狭いとき）。
  /// 先に「あ行〜な行」。どちらも右から左の向き（D146）なので、あ行〜な行は表の右半分。
  public static func halves(_ script: KanaScript) -> [KanaGrid] {
    let table = main(script)
    return [table.columns(5..<10), table.columns(0..<5)]
  }

  /// 濁音・半濁音（5列×5段）。が行が右（D146）。
  public static func dakuon(_ script: KanaScript) -> KanaGrid {
    let columns: [[Character?]] =
      switch script {
      case .hiragana:
        [
          ["が", "ぎ", "ぐ", "げ", "ご"], ["ざ", "じ", "ず", "ぜ", "ぞ"], ["だ", "ぢ", "づ", "で", "ど"],
          ["ば", "び", "ぶ", "べ", "ぼ"], ["ぱ", "ぴ", "ぷ", "ぺ", "ぽ"],
        ]
      case .katakana:
        [
          ["ガ", "ギ", "グ", "ゲ", "ゴ"], ["ザ", "ジ", "ズ", "ゼ", "ゾ"], ["ダ", "ヂ", "ヅ", "デ", "ド"],
          ["バ", "ビ", "ブ", "ベ", "ボ"], ["パ", "ピ", "プ", "ペ", "ポ"],
        ]
      case .abc: []
      }
    return transposed(columns)
  }

  /// 小さい字（と、カタカナの「ヴ」「ー」）。1段に並べる。ぁが右で、右から左（D146）。
  public static func small(_ script: KanaScript) -> KanaGrid {
    switch script {
    case .hiragana:
      KanaGrid(cells: [["ぁ", "ぃ", "ぅ", "ぇ", "ぉ", "っ", "ゃ", "ゅ", "ょ"].reversed()])
    case .katakana:
      KanaGrid(cells: [["ァ", "ィ", "ゥ", "ェ", "ォ", "ッ", "ャ", "ュ", "ョ", "ヴ", "ー"].reversed()])
    case .abc:
      KanaGrid(cells: [])
    }
  }

  /// 地図にのせる字ぜんぶ（50音表 → 濁音 → 小さい字の順）。
  public static func all(_ script: KanaScript) -> [Character] {
    if script == .abc { return AbcTable.all }
    return main(script).characters + dakuon(script).characters + small(script).characters
  }

  /// 書く画面で次の字へ進む順（D192）。あ行から わ行（あいうえお、かきくけこ…）→ 濁音・半濁音 → 小さい字。
  /// `all` は表の見た目の順（上の段から）なので、進む順には使わない。アルファベットは A〜Z、a〜z、0〜9。
  public static func practiceOrder(_ script: KanaScript) -> [Character] {
    rows(script).flatMap(\.characters)
  }

  /// 練習のおすすめ順の段階（§4.1。D37）。1つの文字列が1つの段階。
  /// ひらがなは §4.1 の表、アルファベットと数字は `Content/Packs/abc/pack.json` の `order`。
  /// カタカナは、おすすめ順がまだ決まっていないので、空（あいうえお順になる）。
  public static func recommendedStages(_ script: KanaScript) -> [String] {
    switch script {
    case .hiragana:
      ["くしつへのてこいり", "うとそひんるらや", "たにさきけかせめ", "はまもよろみえわ", "あおなゆすちれぬ", "ほねむふを"]
    case .katakana:
      []
    case .abc:
      [
        "LTIEFH", "ANMK", "VWXYZ", "OCGQ", "DPBR", "UJS", "lit", "oce", "ads", "nmr", "hb", "uvwxz",
        "fkp", "gjy", "q", "1740", "235", "68", "9",
      ]
    }
  }

  /// 練習のおすすめ順に並べた字（D37。§4.1）。段階の中は書いてある順、段階にない字（濁音・小さい字など）は、
  /// 最後に あいうえお順（`practiceOrder`）で付ける。
  public static func recommendedOrder(_ script: KanaScript) -> [Character] {
    let staged = recommendedStages(script).flatMap { Array($0) }
    let inTable = Set(all(script))
    var seen: Set<Character> = []
    var result = staged.filter { inTable.contains($0) && seen.insert($0).inserted }
    result += practiceOrder(script).filter { seen.insert($0).inserted }
    return result
  }

  /// 文字のデータの ID（例: そ → `hira.305d`）。
  public static func characterID(_ char: Character, script: KanaScript) -> String? {
    guard let scalar = char.unicodeScalars.first else { return nil }
    return "\(script.packPrefix).\(String(scalar.value, radix: 16))"
  }

  /// その字がどちらの文字か。
  public static func script(of char: Character) -> KanaScript? {
    KanaScript.allCases.first { all($0).contains(char) }
  }

  /// 行（あ行から順）を、あ行が右になるように並べて表にする。
  private static func transposed(_ columns: [[Character?]]) -> KanaGrid {
    let rows = columns.first?.count ?? 0
    return KanaGrid(cells: (0..<rows).map { row in columns.reversed().map { $0[row] } })
  }
}

/// 地図の「行」（あ行・か行 …）。字の育ちの「はなばたけ」の単位（D151）。
public struct KanaRow: Sendable, Hashable {
  /// 行の先頭の字（あ行なら「あ」）。小さい字の行は先頭の小さい字。
  public let head: Character
  /// 行の字（空きを除く。あ行は あいうえお、や行は やゆよ）。
  public let characters: [Character]
}

extension KanaTable {
  /// 行ごとの字。50音（あ行 → わ行）→ 濁音・半濁音（が行 → ぱ行）→ 小さい字（1つの行）の順。
  public static func rows(_ script: KanaScript) -> [KanaRow] {
    if script == .abc { return AbcTable.rows }
    // 表は列が行（あ行が右端）。右から左へ読んで あ行 → わ行 の順にする。
    func columnRows(_ grid: KanaGrid) -> [KanaRow] {
      (0..<grid.columnCount).reversed().compactMap { column in
        let chars = grid.cells.compactMap { $0[column] }
        return chars.first.map { KanaRow(head: $0, characters: chars) }
      }
    }
    let small = small(script).characters
    // 小さい字の表は右から左に並べてあるので、ぁ から順に直す。
    let smallRow = KanaRow(head: small.last ?? "ぁ", characters: small.reversed())
    return columnRows(main(script)) + columnRows(dakuon(script)) + [smallRow]
  }

  /// その字がある行。
  public static func row(of char: Character, script: KanaScript) -> KanaRow? {
    rows(script).first { $0.characters.contains(char) }
  }
}

/// 文字の地図の大きさの決め方（D125）。
public enum MapLayout {
  /// 字1つの押せる幅の最小。1.5cm はおよそ 78pt（iPad は 1pt が 1/132 インチ）。
  public static let minCell = 78.0
  /// 字の間。見た目は、押せる範囲の中に余白を取って広く見せる。
  public static let gap = 4.0
  /// 画面の両端の余白。
  public static let edge = 8.0
  public static let maxCell = 110.0

  public struct Decision: Sendable, Hashable {
    /// 2つに分けるか。
    public var split: Bool
    /// 字1つの幅。
    public var cell: Double
  }

  /// 幅に 50音表の10列が入るか。入らなければ5列ずつの2つに分ける。
  public static func decide(width: Double, columns: Int = 10) -> Decision {
    let full = fitted(width: width, columns: columns)
    if full >= minCell { return Decision(split: false, cell: min(full, maxCell)) }
    return Decision(
      split: true, cell: min(max(fitted(width: width, columns: columns / 2), minCell), maxCell))
  }

  private static func fitted(width: Double, columns: Int) -> Double {
    (width - 2 * edge - gap * Double(columns - 1)) / Double(columns)
  }
}

/// アルファベットと数字の地図の並べ方（D180）。左から右、上から下に読む（英語の向き）。
public enum AbcTable {
  /// 地図のページ。
  public enum Page: String, Sendable, Hashable, CaseIterable {
    case upper
    case lower
    case digits
  }

  /// 1段の字の数（アルファベット）。A〜G、H〜N、O〜U、V〜Z の4段になる。
  public static let lettersPerRow = 7

  public static let upper: [Character] = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
  public static let lower: [Character] = Array("abcdefghijklmnopqrstuvwxyz")
  public static let digits: [Character] = Array("0123456789")

  /// 地図にのせる字ぜんぶ（大文字 → 小文字 → 数字）。
  public static let all: [Character] = upper + lower + digits

  public static func characters(_ page: Page) -> [Character] {
    switch page {
    case .upper: upper
    case .lower: lower
    case .digits: digits
    }
  }

  /// その字があるページ。
  public static func page(of char: Character) -> Page? {
    Page.allCases.first { characters($0).contains(char) }
  }

  /// ページの表。足りない所は右側が nil。数字は 0〜4、5〜9 の2段。
  public static func grid(_ page: Page) -> KanaGrid {
    let chars = characters(page)
    let perRow = page == .digits ? 5 : lettersPerRow
    let rows: [[Character?]] = stride(from: 0, to: chars.count, by: perRow).map { start in
      let chunk = Array(chars[start..<min(start + perRow, chars.count)])
      return chunk + Array(repeating: nil, count: perRow - chunk.count)
    }
    return KanaGrid(cells: rows)
  }

  /// 地図の段が、そのまま「行」（はなばたけの単位。D151）。
  public static var rows: [KanaRow] {
    Page.allCases.flatMap { page in
      grid(page).cells.compactMap { row in
        let chars = row.compactMap { $0 }
        return chars.first.map { KanaRow(head: $0, characters: chars) }
      }
    }
  }

  /// 4本の線の高さ（マス 0〜1000。上の線・中の線・基本の線・下の線。およそ 5:6:5）。
  /// 大文字は上の線〜基本の線、小文字の丸は中の線〜基本の線、g・j・p・q・y は下の線まで。
  public static let guideLines: [Double] = [70, 340, 660, 930]
  /// 数字の高さ（上と下）。数字はマスのまん中に書く。
  public static let digitRange: ClosedRange<Double> = 140...860
}
