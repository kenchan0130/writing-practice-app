import Observation
import SwiftUI

/// 書いている間と、書き終えた直後の1秒は「←」を効かせないための印（D101）。
@MainActor
@Observable
final class WritingActivity {
  static let lockSeconds: TimeInterval = 1
  private(set) var isWriting = false
  private(set) var lastEnd: Date?

  func began() { isWriting = true }

  func ended(at date: Date = Date()) {
    isWriting = false
    lastEnd = date
  }

  func isLocked(at date: Date = Date()) -> Bool {
    if isWriting { return true }
    guard let lastEnd else { return false }
    return date.timeIntervalSince(lastEnd) < Self.lockSeconds
  }

  /// 入力の出来事から印を更新する。
  func track(_ event: StrokeInputEvent) {
    switch event {
    case .began: began()
    case .ended, .cancelled: ended()
    default: break
    }
  }
}

/// 「←」（D101・D216・D222）。利き手によらず左上に、画面の上に重ねて置く。白い まるの ボタンで、
/// 押せる部分は 104pt 角。書いている間は効かない。
struct BackButton: View {
  /// 「←」が占める幅（104pt）と、すきまをふくめた幅。画面の一番上の段は、これだけ左をあける。
  static let size: CGFloat = 104
  static let slot: CGFloat = 120

  var activity: WritingActivity
  var action: () -> Void

  @State private var locked = false

  private struct Stamp: Equatable {
    var isWriting: Bool
    var lastEnd: Date?
  }

  var body: some View {
    Button {
      guard !activity.isLocked() else { return }
      action()
    } label: {
      // 白い まるに、だいだい色の太い ふち。ふっくらした矢印（D222）。押せる部分は 104pt 角のまま。
      Image(systemName: "arrowshape.backward.fill")
        .font(.system(size: 38, weight: .black))
        .foregroundStyle(Theme.accent)
        .frame(width: 88, height: 88)
        .background(Circle().fill(.white))
        .overlay(Circle().strokeBorder(Theme.accent.opacity(0.85), lineWidth: 5))
        .softShadow()
        .frame(width: Self.size, height: Self.size)
        .contentShape(.circle)
    }
    .buttonStyle(.childPress)
    .opacity(locked ? 0.35 : 1)
    .animation(Motion.fade, value: locked)
    .accessibilityLabel("もどる")
    // 書き始め・書き終わりのときだけ読み直す。書き終えて1秒たったら、効くようにもどす。
    .task(id: Stamp(isWriting: activity.isWriting, lastEnd: activity.lastEnd)) {
      locked = activity.isLocked()
      guard locked, !activity.isWriting, let end = activity.lastEnd else { return }
      let remaining = WritingActivity.lockSeconds - Date().timeIntervalSince(end)
      if remaining > 0 {
        try? await Task.sleep(for: .seconds(remaining))
        guard !Task.isCancelled else { return }
      }
      locked = activity.isLocked()
    }
  }
}

extension View {
  /// 左上に重なる「←」（104pt）の下から、内容を始める。スクロールする内容は、「←」の下を通って消える（D216）。
  func belowBackButton() -> some View {
    safeAreaInset(edge: .top, spacing: 0) {
      Color.clear.frame(height: BackButton.size + 12)
    }
  }
}
