/// 保護者用の確認（D49・D64）。画面や端末に頼らない部品。
///
/// - 問題は 九九の かけ算を数字で書く（3〜9 × 3〜9。すぐ分かる 1・2 の段は出さない。D224・D226）。
/// - 3回まちがえると30秒待つ。
/// - 確認を通ったら、5分間操作がないか画面を閉じるまで有効。

/// かけ算の問題。
public struct GateQuestion: Sendable, Hashable {
  public var left: Int
  public var right: Int

  public init(left: Int, right: Int) {
    self.left = left
    self.right = right
  }

  public var answer: Int { left * right }

  /// 日本語の問題文（例:「7 × 6 の答えを入力してください」）。
  public var japanese: String { "\(left) × \(right) の答えを入力してください" }

  /// 英語の問題文（例: "Enter the answer to 7 × 6"）。
  public var english: String { "Enter the answer to \(left) × \(right)" }

  /// 決まった範囲（3〜9 × 3〜9）から作る。`random` は 0..<1 の数を返す。
  public static func make(random: () -> Double) -> GateQuestion {
    let left = 3 + min(Int(random() * 7), 6)
    let right = 3 + min(Int(random() * 7), 6)
    return GateQuestion(left: left, right: right)
  }
}

/// 保護者用の確認の状態。時刻は秒（呼ぶ側が決める）。
public struct ParentGate: Sendable {
  public static let maxMistakes = 3
  public static let lockSeconds = 30.0
  public static let validSeconds = 5 * 60.0

  public private(set) var question: GateQuestion
  public private(set) var mistakes = 0
  /// この時刻までは答えを受け付けない（3回まちがえたあと）。
  public private(set) var lockedUntil: Double?
  /// 確認を通った最後の操作の時刻。nil は通っていない。
  public private(set) var lastActivity: Double?

  /// 確認が有効な秒数。ふつうは `validSeconds`（5分）。テストだけ短くする。
  public let validity: Double

  private var random: @Sendable () -> Double

  public init(random: @escaping @Sendable () -> Double, validity: Double = Self.validSeconds) {
    self.random = random
    self.validity = validity
    self.question = GateQuestion.make(random: random)
  }

  public enum AnswerResult: Sendable, Equatable {
    case passed
    case wrong(remaining: Int)
    case locked(until: Double)
  }

  /// 答えを確かめる。まちがえたら問題を変える。
  public mutating func answer(_ value: Int, at now: Double) -> AnswerResult {
    if let lockedUntil, now < lockedUntil { return .locked(until: lockedUntil) }
    lockedUntil = nil
    if value == question.answer {
      mistakes = 0
      question = GateQuestion.make(random: random)
      return .passed
    }
    mistakes += 1
    question = GateQuestion.make(random: random)
    if mistakes >= Self.maxMistakes {
      mistakes = 0
      let until = now + Self.lockSeconds
      lockedUntil = until
      return .locked(until: until)
    }
    return .wrong(remaining: Self.maxMistakes - mistakes)
  }

  /// 確認を有効にする。答えが合ったうえで、iPad の確認も要るなら、それも通ってから呼ぶ（D193）。
  public mutating func open(at now: Double) {
    lastActivity = now
  }

  /// いま確認が有効か（5分間操作がなければ切れる）。
  public func isOpen(at now: Double) -> Bool {
    guard let lastActivity else { return false }
    return now - lastActivity < validity
  }

  /// 保護者用の画面で操作したとき（有効な時間を延ばす）。
  public mutating func touch(at now: Double) {
    if isOpen(at: now) { lastActivity = now }
  }

  /// 保護者用の画面を閉じたとき。
  public mutating func close() {
    lastActivity = nil
  }
}
