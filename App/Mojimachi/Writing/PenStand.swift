import RecordKit
import SwiftUI
import UIKit

extension PenColor {
  var color: Color {
    let c = rgb
    return Color(red: c.red, green: c.green, blue: c.blue)
  }

  var uiColor: UIColor {
    let c = rgb
    return UIColor(red: c.red, green: c.green, blue: c.blue, alpha: 1)
  }
}

/// ペンの色を変えるボタン（D88・D210）。「ペンたて」の文字はやめ、いまの色のペンの絵だけにした。
/// 押すと、ボタンのそばに8色の吹き出し（ポップオーバー）が開く。押せる部分は 104pt 角（D101）。
struct PenButton: View {
  /// 帯の幅（画面の幅の割合。D218）。
  var width: CGFloat = 104
  @State private var isOpen = false

  var body: some View {
    let store = ProgressStore.shared
    Button {
      isOpen = true
    } label: {
      ZStack {
        Image(systemName: "pencil")
          .font(.system(size: 44, weight: .bold))
          .foregroundStyle(store.penColor.color)
        // いまの色の丸（ペンの絵だけだと、白や黒の色が分かりにくい）。
        Circle().fill(store.penColor.color)
          .frame(width: 26, height: 26)
          .overlay(Circle().stroke(.white, lineWidth: 3))
          .shadow(radius: 1)
          .offset(x: 26, y: 26)
      }
      .frame(minWidth: width, minHeight: 104)
      .background(.white, in: .rect(cornerRadius: Theme.Radius.button))
      .softShadow()
    }
    .buttonStyle(.childPress)
    // 向きは決めない（横向きで下に出すと切れる。場所のある側に自動で出る。D218）。
    .popover(isPresented: $isOpen) {
      PenColorPicker(title: "ペンの いろを えらぼう", onClose: nil, compact: true) { color in
        store.setPenColor(color)
        isOpen = false
      }
      .padding(24)
      .presentationBackground(Theme.paper)
      .presentationCompactAdaptation(.popover)
    }
    .accessibilityLabel("ペンの いろ")
    .accessibilityIdentifier("penButton")
  }
}

/// 8色から選ぶ画面。色のボタンは 104pt 以上。
struct PenColorPicker: View {
  var title: LocalizedStringKey
  /// 閉じるボタン（なければ出さない。最初の起動では色を選んでもらう）。
  var onClose: (() -> Void)?
  /// 小さな窓（ポップオーバー）用: 見出しなしで、丸を少し小さく並べる（横向きでも切れない。D218）。
  var compact = false
  var onPick: (PenColor) -> Void

  private var columns: [GridItem] {
    Array(repeating: GridItem(.fixed(compact ? 104 : 120), spacing: compact ? 16 : 24), count: 4)
  }

  var body: some View {
    let store = ProgressStore.shared
    let current: PenColor? = store.needsPenColorChoice ? nil : store.penColor
    VStack(spacing: 32) {
      if !compact { Text(title).font(.ui(36, bold: true)).foregroundStyle(Theme.ink) }
      LazyVGrid(columns: columns, spacing: compact ? 16 : 24) {
        ForEach(PenColor.allCases, id: \.self) { color in
          Button {
            onPick(color)
          } label: {
            ZStack {
              Circle().fill(color.color)
              if color == current {
                Image(systemName: "checkmark")
                  .font(.system(size: 44, weight: .heavy))
                  .foregroundStyle(.white)
              }
            }
            .frame(width: compact ? 104 : 112, height: compact ? 104 : 112)
            .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 4))
            .shadow(radius: 3)
          }
          .buttonStyle(.childPress)
          .accessibilityLabel(color.label)
        }
      }
      if let onClose {
        Button(action: onClose) { Text("とじる") }
          .buttonStyle(PillButtonStyle(color: Theme.blue, minWidth: 200))
          .accessibilityIdentifier("popDialogButton")
      }
    }
  }
}
