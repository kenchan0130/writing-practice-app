import ContentModel
import EntitlementKit

/// ことばが書けるか・鍵がかかっているかの決まり（D7・D90・D93・D199）。
/// 決まりは `EntitlementKit` の `Entitlements`。ここは、ことばの字から文字の種類を決めて、つなぐだけ。
enum WordAccess {
  /// ことばの文字の種類（権利の決まり側。ひらがな・カタカナ・英語）。字がまざったことばは nil。
  static func script(of word: String) -> Script? {
    WordText.script(of: word)?.entitlementScript
  }

  /// そのことばが書けるか。ひらがなは、無料の30語か、どれか1つ購入しているとき（D223）。
  /// カタカナ・英語は、パックを持っているか、おためしのことば（バス・cat）のとき。
  static func canWrite(_ word: String, entitlements: Entitlements) -> Bool {
    guard let script = script(of: word) else { return true }
    return entitlements.canWrite(word: word, in: script)
  }

  /// 鍵がかかっているときの、鍵のカードが指すもの。書けるなら nil（D223）。
  static func lockTarget(of word: String, entitlements: Entitlements) -> LockTarget? {
    guard let script = script(of: word) else { return nil }
    return entitlements.lockTarget(word: word, in: script)
  }

  /// 地図・ずかんの出し分けに渡す、ことばの状態（D223）。
  static func availability(of word: String, entitlements: Entitlements) -> WordAvailability {
    guard let script = script(of: word) else { return .open }
    guard entitlements.canWrite(word: word, in: script) else { return .locked }
    let onlyTrial = script != .hiragana && !entitlements.isUnlocked(script)
    return onlyTrial && Trial.isTrialWord(word, in: script) ? .trial : .open
  }

  /// `WordAvailability` を返す関数にして渡す（`WordMapIndex`・`Zukan` の出し分け用）。
  static func availability(entitlements: Entitlements) -> (String) -> WordAvailability {
    { availability(of: $0, entitlements: entitlements) }
  }

  /// この字を書いたとき、文字の地図のスタンプ（記録）を付けてよいか（D93）。
  /// おためしのことばの中だけで書いた字（バスの「バ」「ス」）には付けない。おためしの字には付ける。
  static func stamps(_ char: Character, entitlements: Entitlements) -> Bool {
    guard let script = KanaTable.script(of: char)?.entitlementScript else { return true }
    return entitlements.canWrite(char, in: script)
  }
}
