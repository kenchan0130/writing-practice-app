import SwiftUI

extension View {
  /// 取り返しのつかない操作の確認（D217。D49・D64・D116 の「3秒長押し」を置き換える）。
  /// 何が消えて何が残るかを題と説明に書き、赤い実行ボタンを出す。
  /// 「iPad のパスコードも求める」がオンなら、実行の前に iPad の認証を求める（D64）。
  /// 認証を待つあいだに保護者用の画面が閉じたときは、実行しない（D220）。
  func destructiveConfirmation(
    _ title: LocalizedStringKey, isPresented: Binding<Bool>, message: LocalizedStringKey,
    actionTitle: LocalizedStringKey, action: @escaping () -> Void
  ) -> some View {
    modifier(
      DestructiveConfirmation(
        title: title, isPresented: isPresented, message: message, actionTitle: actionTitle,
        action: action))
  }
}

private struct DestructiveConfirmation: ViewModifier {
  var title: LocalizedStringKey
  @Binding var isPresented: Bool
  var message: LocalizedStringKey
  var actionTitle: LocalizedStringKey
  var action: () -> Void

  /// この画面が（保護者用の画面が）まだ開いているか。
  @State private var isOpen = true

  func body(content: Content) -> some View {
    content
      .onAppear { isOpen = true }
      .onDisappear { isOpen = false }
      .confirmationDialog(title, isPresented: $isPresented, titleVisibility: .visible) {
        Button(actionTitle, role: .destructive) {
          Task {
            if await DeviceAuth.confirmIfRequired(), isOpen { action() }
          }
        }
        Button("キャンセル", role: .cancel) {}
      } message: {
        Text(message)
      }
  }
}
