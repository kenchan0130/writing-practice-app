import Foundation

/// 子ども1人ごとの練習の設定（D227）。すべて「まだ決めていない」を表せるよう、nil を許す。
/// 判定のおまかせ・お手本の速さ・主人公は、RecordKit が他の部品に頼らないよう、文字（rawValue）で持つ。
/// 音の大きさ・おとなしモード・iPad の確認・iCloud は、この iPad ぜんたいの設定なので、ここには入れない。
public struct ChildSettings: Sendable, Hashable, Codable {
  /// 判定のおまかせ設定（`JudgePreset` の rawValue。D22）。
  public var judgePreset: String?
  /// とめ・はね・はらいのヒントを出す（D145）。
  public var showsEndingHints: Bool?
  /// お手本の速さ（`slow`・`normal`・`fast`）。
  public var modelSpeed: String?
  /// マスを大きくする。
  public var largeGrid: Bool?
  /// 筆圧を使う（D66）。
  public var usesPressure: Bool?
  /// 字幕（吹き出し）を出す。
  public var showsSubtitles: Bool?
  /// 主人公（`MainCharacter` の rawValue。`ton`・`run`・`hira`。D39）。
  public var mainCharacter: String?

  public init(
    judgePreset: String? = nil, showsEndingHints: Bool? = nil, modelSpeed: String? = nil,
    largeGrid: Bool? = nil, usesPressure: Bool? = nil, showsSubtitles: Bool? = nil,
    mainCharacter: String? = nil
  ) {
    self.judgePreset = judgePreset
    self.showsEndingHints = showsEndingHints
    self.modelSpeed = modelSpeed
    self.largeGrid = largeGrid
    self.usesPressure = usesPressure
    self.showsSubtitles = showsSubtitles
    self.mainCharacter = mainCharacter
  }

  /// まだ何も決めていない。
  public var isEmpty: Bool { self == ChildSettings() }

  /// 最初の値（新しい子はこれで始める。D227）。
  public static let defaults = Resolved(
    judgePreset: "hajimete", showsEndingHints: true, modelSpeed: "normal", largeGrid: false,
    usesPressure: true, showsSubtitles: true, mainCharacter: "ton")

  /// 決まった値（すべて入っている）。
  public struct Resolved: Sendable, Hashable {
    public var judgePreset: String
    public var showsEndingHints: Bool
    public var modelSpeed: String
    public var largeGrid: Bool
    public var usesPressure: Bool
    public var showsSubtitles: Bool
    public var mainCharacter: String

    /// 全部の値を、その子の決めた値として持つ設定にする（新しい子を作るとき）。
    public var asSettings: ChildSettings {
      ChildSettings(
        judgePreset: judgePreset, showsEndingHints: showsEndingHints, modelSpeed: modelSpeed,
        largeGrid: largeGrid, usesPressure: usesPressure, showsSubtitles: showsSubtitles,
        mainCharacter: mainCharacter)
    }
  }

  /// 前の設定 `old` から変わった項目だけを入れた設定（変わらない項目は nil）。
  /// 保存では、変えた項目だけを書く。古い写しの値で、ほかの iPad の新しい値を上書きしないため（D227）。
  public func changes(from old: ChildSettings) -> ChildSettings {
    func changed<T: Equatable>(_ new: T?, _ old: T?) -> T? { new != old ? new : nil }
    return ChildSettings(
      judgePreset: changed(judgePreset, old.judgePreset),
      showsEndingHints: changed(showsEndingHints, old.showsEndingHints),
      modelSpeed: changed(modelSpeed, old.modelSpeed),
      largeGrid: changed(largeGrid, old.largeGrid),
      usesPressure: changed(usesPressure, old.usesPressure),
      showsSubtitles: changed(showsSubtitles, old.showsSubtitles),
      mainCharacter: changed(mainCharacter, old.mainCharacter))
  }

  /// 3段で決める（D227）。その子が決めた値 → この iPad の前の全体の値（`legacy`）→ 最初の値。
  /// 前の版では設定が iPad ぜんたいに1つだった。子ごとに分けたあとも、その子が変えるまでは同じに見える。
  public func resolved(legacy: ChildSettings) -> Resolved {
    let base = Self.defaults
    return Resolved(
      judgePreset: judgePreset ?? legacy.judgePreset ?? base.judgePreset,
      showsEndingHints: showsEndingHints ?? legacy.showsEndingHints ?? base.showsEndingHints,
      modelSpeed: modelSpeed ?? legacy.modelSpeed ?? base.modelSpeed,
      largeGrid: largeGrid ?? legacy.largeGrid ?? base.largeGrid,
      usesPressure: usesPressure ?? legacy.usesPressure ?? base.usesPressure,
      showsSubtitles: showsSubtitles ?? legacy.showsSubtitles ?? base.showsSubtitles,
      mainCharacter: mainCharacter ?? legacy.mainCharacter ?? base.mainCharacter)
  }
}
