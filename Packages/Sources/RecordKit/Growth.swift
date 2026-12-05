/// 字の育ち方の名前（D151）。文字の地図の4つの状態（`MapState`）に、育つ名前を付ける。
/// たね（まだ）→ め（れんしゅうちゅう）→ つぼみ（なぞって かけた）→ はな（ひとりで かけた）。
public enum GrowthStage: Int, Sendable, Hashable, CaseIterable {
  case seed
  case sprout
  case bud
  case flower

  public init(_ state: MapState) {
    switch state {
    case .notYet: self = .seed
    case .practicing: self = .sprout
    case .traced: self = .bud
    case .wroteAlone: self = .flower
    }
  }

  /// 子どもに見せる名前（ひらがな）。
  public var name: String {
    switch self {
    case .seed: "たね"
    case .sprout: "め"
    case .bud: "つぼみ"
    case .flower: "はな"
    }
  }

  /// この名前の意味（凡例に添える）。これまでの地図の言い方。
  public var meaning: String {
    switch self {
    case .seed: "まだ"
    case .sprout: "れんしゅうちゅう"
    case .bud: "なぞって かけた"
    case .flower: "ひとりで かけた"
    }
  }
}

extension MapState {
  /// 育ち方の名前。
  public var growth: GrowthStage { GrowthStage(self) }
}
