import SwiftUI

/// 「たからもの」の中の2つの場所を切り替える、大きなタブ（D212・D213）。「←」と同じ行に出す。
/// 絵が先、短い ことばを添える。選んでいるほうは色が付き、切り替えると色の板が すべるように動く。
/// 押せる部分は 104pt 角以上（D101）。
struct TreasureTabs: View {
  enum Tab: String, CaseIterable {
    case town
    case house

    var title: LocalizedStringKey { self == .town ? "まち" : "いえ" }
    var asset: String { self == .town ? "place-omise" : "place-ie" }
    var identifier: String { self == .town ? "tabTown" : "tabHouse" }
  }

  var selection: Tab
  var onSelect: (Tab) -> Void

  @Namespace private var highlight

  var body: some View {
    HStack(spacing: 8) {
      ForEach(Tab.allCases, id: \.self) { tab in
        let selected = tab == selection
        Button {
          guard !selected else { return }
          SoundPlayer.shared.play(.tap)
          onSelect(tab)
        } label: {
          HStack(spacing: 10) {
            Image(tab.asset)
              .resizable()
              .scaledToFit()
              .frame(width: 72, height: 72)
              .accessibilityHidden(true)
            Text(tab.title)
              .font(.ui(30, bold: true))
              .foregroundStyle(selected ? Color.white : Theme.ink)
          }
          .frame(minWidth: 184, minHeight: 104)
          .padding(.horizontal, 12)
          .background {
            if selected {
              RoundedRectangle(cornerRadius: Theme.Radius.card)
                .fill(Theme.green.gradient)
                .matchedGeometryEffect(id: "highlight", in: highlight)
            }
          }
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(tab.identifier)
      }
    }
    .padding(6)
    .background(.white.opacity(0.85), in: .rect(cornerRadius: Theme.Radius.card + 6))
    .softShadow()
  }
}
