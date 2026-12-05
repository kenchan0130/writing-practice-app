import SwiftUI

/// 「たからもの」の中の2つの場所を切り替える、大きなタブ（D212・D213・D216）。「←」の右に出す。
/// 絵が先、短い ことばを添える。1つのカプセルの中を、選んでいる白い板がすべって動く（`ChildSegmented`）。
/// 押せる部分は 104pt 角以上（D101）。
struct TreasureTabs: View {
  enum Tab: String, CaseIterable {
    case town
    case house

    var title: String { self == .town ? String(localized: "まち") : String(localized: "いえ") }
    var asset: String { self == .town ? "part-tab-machi" : "place-ie" }
    var identifier: String { self == .town ? "tabTown" : "tabHouse" }
  }

  var selection: Tab
  var onSelect: (Tab) -> Void

  var body: some View {
    ChildSegmented(
      segments: Tab.allCases.map {
        .init(id: $0, title: $0.title, asset: $0.asset, identifier: $0.identifier)
      },
      selection: selection, onScene: true, onSelect: onSelect)
  }
}
