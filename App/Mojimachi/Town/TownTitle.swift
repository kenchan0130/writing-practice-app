import SwiftUI

/// クローゼットの題（「ゆうとの クローゼット」。呼び名がなければ「わたしの クローゼット」。§3.9）。
/// 「←」と同じ行に出す（まちといえは、題を出さず、大きなタブにした。`TreasureTabs`。D212・D213）。
enum TownTitle {
  @MainActor static func text(for screen: ContentView.Screen?) -> String? {
    guard screen == .closet else { return nil }
    let name =
      ProgressStore.shared.currentProfile?.name.trimmingCharacters(in: .whitespaces) ?? ""
    return name.isEmpty
      ? String(localized: "わたしの クローゼット") : String(localized: "\(name)の クローゼット")
  }
}
