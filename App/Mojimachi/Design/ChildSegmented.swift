import SwiftUI

/// 子どもの画面の切り替え（D216）。1つのカプセルの中を、選んでいる白い板がすべって動く。
/// 絵と字、または字だけ。押せる部分は高さ 104pt 以上。色は足さない（板は白、土台はうすい茶色）。
/// 地図の字の種類・ページ、ABC／あいう、たからもの（まち・いえ）に使う。
struct ChildSegmented<ID: Hashable>: View {
  struct Segment {
    var id: ID
    var title: String
    /// 絵（アセット名）。なければ字だけ。
    var asset: String?
    var identifier: String?

    init(id: ID, title: String, asset: String? = nil, identifier: String? = nil) {
      self.id = id
      self.title = title
      self.asset = asset
      self.identifier = identifier
    }
  }

  var segments: [Segment]
  var selection: ID
  /// 小さい字（ページの切り替えなど）。
  var small = false
  /// 全画面の絵（まち・いえ。夜は暗い空）の上に出すとき、土台を紙のように白くして、選んでいない字も読めるようにする。
  var onScene = false
  var onSelect: (ID) -> Void

  @Namespace private var plate

  var body: some View {
    HStack(spacing: 4) {
      ForEach(segments, id: \.id) { segment in
        let selected = segment.id == selection
        Button {
          guard !selected else { return }
          onSelect(segment.id)
        } label: {
          HStack(spacing: 10) {
            if let asset = segment.asset {
              Image(asset)
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
            }
            Text(segment.title)
              .font(.ui(small ? 28 : 32, bold: true))
              .foregroundStyle(selected ? Theme.ink : Theme.inkSoft)
              .lineLimit(1)
              .minimumScaleFactor(0.7)
          }
          .padding(.horizontal, 24)
          .frame(minWidth: 104, minHeight: 104)
          .background {
            if selected {
              Capsule()
                .fill(Color.white)
                .softShadow(Theme.Shadow(color: .black.opacity(0.1), radius: 6, y: 3))
                .matchedGeometryEffect(id: "plate", in: plate)
            }
          }
          .contentShape(.capsule)
        }
        .buttonStyle(.childPress)
        .accessibilityLabel(segment.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(segment.identifier ?? segment.title)
      }
    }
    .padding(6)
    .background {
      if onScene {
        Capsule().fill(Color.white.opacity(0.78))
          .softShadow(Theme.Shadow(color: .black.opacity(0.12), radius: 8, y: 3))
      } else {
        Capsule().fill(Theme.ink.opacity(0.08))
      }
    }
    .animation(Motion.gentle, value: selection)
  }
}
