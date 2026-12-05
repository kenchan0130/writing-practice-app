import Foundation

/// ステッカーの記録（§3.3・§3.5・D54）。画面や保存の仕組みに頼らない部品。
///
/// 「おたのしみ ボックス」から出たステッカーと、貼った・はがした を、追加するだけの行で持つ（D44）。
/// いまどこに貼ってあるかは、行から いつも同じ計算で決める。2台の iPad の行を合わせても同じ結果になる（D82）。
public struct StickerEvent: Sendable, Hashable, Codable, Identifiable {
  public enum Action: String, Sendable, Hashable, Codable {
    /// おたのしみ ボックスから出た（手に入れた）。
    case earned
    /// 貼った（場所を変えたときも、この行を足す）。
    case placed
    /// はがした。
    case removed
  }

  /// 貼るところ。
  public enum Surface: String, Sendable, Hashable, Codable, CaseIterable {
    /// わたしのまち。
    case town
    /// ずかんの表紙。
    case zukan
    /// キャラクターのいえの なか（D213）。x・y は部屋の幅・高さに対する割合（0〜1）。
    case house
  }

  public var id: UUID
  public var date: Date
  public var action: Action
  /// どのステッカーの行か（手に入れた行の ID。手に入れた行では `id` と同じ）。
  public var itemID: UUID
  /// 絵の名前（手に入れた行だけ。例: `hoshi`）。
  public var sticker: String
  /// 貼ったところ（貼った行だけ）。
  public var surface: Surface?
  /// 貼った位置（貼った行だけ）。単位は貼るところが決める。
  public var x: Double
  public var y: Double

  public init(
    id: UUID = UUID(), date: Date, action: Action, itemID: UUID? = nil, sticker: String = "",
    surface: Surface? = nil, x: Double = 0, y: Double = 0
  ) {
    self.id = id
    self.date = date
    self.action = action
    self.itemID = itemID ?? id
    self.sticker = sticker
    self.surface = surface
    self.x = x
    self.y = y
  }
}

/// 貼ってある場所。
public struct StickerPlacement: Sendable, Hashable {
  public var surface: StickerEvent.Surface
  public var x: Double
  public var y: Double

  public init(surface: StickerEvent.Surface, x: Double, y: Double) {
    self.surface = surface
    self.x = x
    self.y = y
  }
}

/// 持っているステッカー 1枚。
public struct OwnedSticker: Sendable, Hashable, Identifiable {
  /// 手に入れた行の ID。
  public var id: UUID
  /// 絵の名前。
  public var sticker: String
  /// 手に入れた時間。
  public var date: Date
  /// 貼ってある場所。貼っていなければ nil（ステッカーの入れ物の中）。
  public var placement: StickerPlacement?

  public init(id: UUID, sticker: String, date: Date, placement: StickerPlacement? = nil) {
    self.id = id
    self.sticker = sticker
    self.date = date
    self.placement = placement
  }
}

/// おたのしみ ボックスの、きょうの状態。
public enum TreatBoxState: String, Sendable, Hashable {
  /// 次の箱まで、まだ字が足りない。
  case notYet
  /// あけられる。
  case ready
  /// いま あけられる箱は ない（あけたばかり、または きょうの上限まで あけた）。
  case opened
}

public enum StickerBook {
  /// 行から、持っているステッカーと、貼ってある場所を計算する（手に入れた順）。
  /// - 同じ ID の行は 1つに数える。
  /// - 貼った・はがした は、いちばん新しい行が勝つ（時間が同じなら、行の ID の順）。
  /// - 手に入れた行のないステッカーの行は、数えない。
  public static func owned(_ events: [StickerEvent]) -> [OwnedSticker] {
    var seen = Set<UUID>()
    let events = events.filter { seen.insert($0.id).inserted }.sorted(by: isOlder)
    var order: [UUID] = []
    var owned: [UUID: OwnedSticker] = [:]
    for event in events where event.action == .earned && owned[event.id] == nil {
      order.append(event.id)
      owned[event.id] = OwnedSticker(id: event.id, sticker: event.sticker, date: event.date)
    }
    for event in events where owned[event.itemID] != nil {
      switch event.action {
      case .earned: break
      case .placed:
        guard let surface = event.surface else { continue }
        owned[event.itemID]?.placement = StickerPlacement(surface: surface, x: event.x, y: event.y)
      case .removed:
        owned[event.itemID]?.placement = nil
      }
    }
    return order.compactMap { owned[$0] }
  }

  /// 字を何字書くと、おたのしみ ボックスが 1つ あけられるか（D214）。
  public static let lettersPerBox = 5
  /// 1日に あけられる箱の数の上限（D214）。
  public static let maxBoxesPerDay = 3

  /// 「字を 1つ書き終えた」と数える記録の時間（D214）。
  /// 1字の練習では、④ じぶんで に合格した記録だけが、その字を書き終えた記録（②③の途中の合格は、
  /// 次のステップに進んだ記録なので数えない）。ことばの中では、字が 1つ書けるごとに 1行ずつ残る
  /// （合格した行だけ。書けずに先へ進んだ字は数えない）。保存の形は変えずに、記録から決める。
  public static func finishedLetterDates(_ records: [CharacterRecord]) -> [Date] {
    records.filter { $0.passed && ($0.word != nil || $0.stage == .jibunde) }.map(\.date)
  }

  /// おたのしみ ボックスの状態（§3.5・D214）。字を 5字書くごとに 1つ あけられる。1日に 3つまで。
  /// - 待っている箱は 1つだけ。あけないまま字を書いても、箱は たまらない。
  ///   あけたとき（いちばん新しい「手に入れた」行）までに書いた字の数から、次の 5字を数える。
  /// - Parameters:
  ///   - letters: 字を書いた時間（きょう以外が混ざっていてもよい。ことばの中の字も1字ずつ数える）。
  ///   - events: ステッカーの行。
  public static func boxState(
    letters: [Date], events: [StickerEvent], now: Date, calendar: Calendar
  ) -> TreatBoxState {
    let start = calendar.startOfDay(for: now)
    guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return .notYet }
    let opens = events.filter { $0.action == .earned && $0.date >= start && $0.date < end }
      .map(\.date)
    if opens.count >= maxBoxesPerDay { return .opened }
    let today = letters.filter { $0 >= start && $0 < end }
    let lastOpen = opens.max()
    // あけた時までに書いた字の数。次の箱は、その数の次の 5字の区切りで あく。
    let before = lastOpen.map { open in today.filter { $0 <= open }.count } ?? 0
    let needed = (before / lettersPerBox + 1) * lettersPerBox
    if today.count >= needed { return .ready }
    return opens.isEmpty ? .notYet : .opened
  }

  /// 貼る位置を、貼るところの中（0〜`maxX`、0〜1）におさめる。
  public static func clamped(x: Double, y: Double, maxX: Double = 1) -> (x: Double, y: Double) {
    let x = x.isFinite ? x : 0
    let y = y.isFinite ? y : 0
    return (min(max(x, 0), max(maxX, 0)), min(max(y, 0), 1))
  }

  private static func isOlder(_ a: StickerEvent, _ b: StickerEvent) -> Bool {
    a.date != b.date ? a.date < b.date : a.id.uuidString < b.id.uuidString
  }
}
