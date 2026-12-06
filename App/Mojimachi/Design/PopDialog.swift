import Observation
import SwiftUI

/// 子どもの画面のダイアログ（D155・D216）。iPadOS 標準の `alert`・`confirmationDialog`・シートは使わず、
/// 紙の色の大きなカード・キャラクターと短い言葉・右上の丸い「×」・ふわっと出る動きで、ぼかした後ろの上に出す。
/// 画面のどこからでも `PopPresenter.shared` で出し、いちばん上の `PopHost` が描く。
@MainActor
@Observable
final class PopPresenter {
  static let shared = PopPresenter()

  private(set) var id: String?
  private(set) var content: AnyView?
  /// 後ろを押して閉じてよいか（害のないものだけ true）。
  private(set) var dismissesOnBackdrop = false
  /// 右上の丸い「×」を出すか（後ろを押して閉じてよいものは、初めから出す）。
  private(set) var showsClose = false
  private(set) var closeIdentifier = "popClose"
  /// カードの幅の上限（ふつうは 600。中身が多いもの〔おもちゃばこ〕は広くする）。
  private(set) var maxWidth: CGFloat = 600
  private var onDismiss: (() -> Void)?

  /// ダイアログを出す。`id` が同じものを出し直すと置きかえる。
  func show<Content: View>(
    id: String, dismissesOnBackdrop: Bool = false,
    closeIdentifier: String = "popClose", sound: SoundPlayer.Effect? = .dialog,
    maxWidth: CGFloat = 600, onDismiss: (() -> Void)? = nil,
    @ViewBuilder content: () -> Content
  ) {
    if self.id != id, let sound { SoundPlayer.shared.play(sound) }
    self.id = id
    self.content = AnyView(content())
    self.dismissesOnBackdrop = dismissesOnBackdrop
    self.showsClose = dismissesOnBackdrop
    self.closeIdentifier = closeIdentifier
    self.maxWidth = maxWidth
    self.onDismiss = onDismiss
  }

  /// `id` のダイアログを閉じる（ほかのダイアログに置きかわっていたら何もしない）。
  func dismiss(id: String) {
    guard self.id == id else { return }
    clear()
  }

  /// 後ろを押した・下へ払った・「×」を押して閉じたとき。
  fileprivate func backdropTapped() {
    guard dismissesOnBackdrop else { return }
    let handler = onDismiss
    clear()
    handler?()
  }

  private func clear() {
    id = nil
    content = nil
    onDismiss = nil
  }

  /// 短い言葉と、ボタン1つの案内（鍵の字など。D150）。
  func notice(
    _ message: String, button: LocalizedStringKey = "わかった", sound: SoundPlayer.Effect? = .dialog
  ) {
    show(id: "notice", sound: sound) {
      PopMessage(message: message, buttonTitle: button) { [weak self] in
        self?.dismiss(id: "notice")
      }
    }
  }
}

/// いちばん上に置く。ダイアログがあるときだけ、ぼかした後ろとカードを出す（D216）。
/// 後ろを押す・下へ払う・「×」で閉じる（閉じてよいものだけ）。
struct PopHost: View {
  private let presenter = PopPresenter.shared
  @State private var dragY: CGFloat = 0

  var body: some View {
    ZStack {
      if let content = presenter.content {
        backdrop
        card(content)
          .id(presenter.id)
          .transition(Motion.overlayTransition)
      }
    }
    .animation(Motion.gentle, value: presenter.id)
    .onChange(of: presenter.id) { dragY = 0 }
  }

  /// ぼかして、あたたかい色を うすくのせる。
  private var backdrop: some View {
    Rectangle()
      .fill(.ultraThinMaterial)
      .overlay(Theme.background.opacity(0.35))
      .ignoresSafeArea()
      .contentShape(.rect)
      .onTapGesture { presenter.backdropTapped() }
      .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(Motion.fade)))
      .accessibilityHidden(true)
  }

  private func card(_ content: AnyView) -> some View {
    content
      .padding(32)
      .padding(.top, presenter.showsClose ? 24 : 0)
      .frame(maxWidth: presenter.maxWidth)
      .background(
        Theme.paper, in: .rect(cornerRadius: Theme.Radius.large, style: .continuous)
      )
      .softShadow(Theme.Shadow(color: .black.opacity(0.18), radius: 24, y: 12))
      .overlay(alignment: .topTrailing) {
        if presenter.showsClose { closeButton.offset(x: 28, y: -28) }
      }
      .offset(y: dragY)
      .gesture(swipeDown)
      .padding(36)
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isModal)
      .accessibilityAction(.escape) { presenter.backdropTapped() }
  }

  /// 右上の丸い「×」（押せる部分は 104pt。どのダイアログも同じ場所・同じ大きさ）。
  private var closeButton: some View {
    Button {
      presenter.backdropTapped()
    } label: {
      Image(systemName: "xmark")
        .font(.system(size: 36, weight: .bold))
        .foregroundStyle(Theme.ink)
        .frame(width: 88, height: 88)
        .background(.white, in: .circle)
        .softShadow()
        .frame(width: 104, height: 104)
        .contentShape(.circle)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("とじる")
    .accessibilityIdentifier(presenter.closeIdentifier)
  }

  /// 下へ払って閉じる（閉じてよいダイアログだけ。中の ScrollView の動きは そちらが先）。
  private var swipeDown: some Gesture {
    DragGesture(minimumDistance: 16)
      .onChanged { value in
        guard presenter.dismissesOnBackdrop else { return }
        withTransaction(Transaction(animation: nil)) { dragY = max(0, value.translation.height) }
      }
      .onEnded { value in
        guard presenter.dismissesOnBackdrop else { return }
        if value.translation.height > 120 || value.predictedEndTranslation.height > 260 {
          presenter.backdropTapped()
        } else {
          withAnimation(Motion.gentle) { dragY = 0 }
        }
      }
  }
}

/// キャラクターと短い言葉と、大きなボタン1つ。
struct PopMessage: View {
  var message: String
  var buttonTitle: LocalizedStringKey
  var action: () -> Void

  var body: some View {
    VStack(spacing: 24) {
      MainCharacterArt(character: ProgressStore.shared.mainCharacter, size: 120)
      Text(message)
        .font(.ui(34, bold: true))
        .foregroundStyle(Theme.ink)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
      Button(action: action) { Text(buttonTitle) }
        .buttonStyle(PillButtonStyle(color: Theme.green, minWidth: 240))
        .accessibilityIdentifier("popDialogButton")
    }
  }
}
