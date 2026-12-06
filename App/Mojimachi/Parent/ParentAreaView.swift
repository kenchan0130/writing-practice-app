import ComposableArchitecture
import EntitlementKit
import JudgeKit
import RecordKit
import SwiftUI

/// 保護者用の画面の上に出ているシート・ブラウザの数（D193）。
/// 出ているあいだは、5分の「操作がない」を数えない（入力中に画面が閉じて、書いたものが消えないように）。
@MainActor
final class ParentModalTracker {
  static let shared = ParentModalTracker()
  private var count = 0

  /// 何かが重なっているか。購入の処理中（Apple の確認の画面が出る）も含める。
  var isPresenting: Bool { count > 0 || PurchaseStore.shared.isWorking }

  fileprivate func appear() { count += 1 }
  fileprivate func disappear() { count = max(0, count - 1) }
}

extension View {
  /// このシート・ブラウザが出ているあいだ、保護者用の画面を5分で閉じない（D193）。
  func pausesParentTimeout() -> some View {
    onAppear { ParentModalTracker.shared.appear() }
      .onDisappear { ParentModalTracker.shared.disappear() }
  }
}

/// 保護者用の画面の項目（D116・D217・D227）。左の列の行になる。
/// 「書く練習」「表示」は、見ている子の設定。「この iPad の音」は、iPad ぜんたいの設定。
enum ParentPage: String, Hashable, CaseIterable {
  case records, profiles, writing, display, sound, purchase, data, support

  var title: LocalizedStringKey {
    switch self {
    case .records: "学習記録"
    case .profiles: "子どもたち"
    case .writing: "書く練習"
    case .display: "表示"
    case .sound: "この iPad の音"
    case .purchase: "購入"
    case .data: "データとプライバシー"
    case .support: "サポート"
    }
  }

  var systemImage: String {
    switch self {
    case .records: "chart.bar.fill"
    case .profiles: "person.2.fill"
    case .writing: "pencil.and.scribble"
    case .display: "captions.bubble.fill"
    case .sound: "speaker.wave.2.fill"
    case .purchase: "bag.fill"
    case .data: "hand.raised.fill"
    case .support: "questionmark.circle.fill"
    }
  }

  /// 色は 4 色だけ（青・オレンジ・緑・灰色）。
  var color: Color {
    switch self {
    case .records, .purchase: .blue
    case .profiles, .writing, .display, .sound: Theme.accent
    case .data: .green
    case .support: .gray
    }
  }
}

/// 設定アプリのような、色つきの四角の中に白い絵を置いた行の見出し。
private struct ParentRowLabel: View {
  var title: LocalizedStringKey
  var systemImage: String
  var color: Color

  var body: some View {
    Label {
      Text(title)
    } icon: {
      Image(systemName: systemImage)
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(.white)
        .frame(width: 30, height: 30)
        .background(color.gradient, in: .rect(cornerRadius: 7))
    }
  }
}

extension View {
  /// 右の中身は、広がりすぎないよう 約700pt までにして、中央に置く（D217）。
  func parentDetailWidth() -> some View {
    frame(maxWidth: 700)
      .frame(maxWidth: .infinity)
      .background(Color(.systemGroupedBackground).ignoresSafeArea())
  }
}

/// 保護者用の画面（D116・D217）。iPad の設定アプリと同じ、左に項目・右に中身の作り。
/// 1枚の標準のシートの中に出す。確認（`ParentGateSheet`）を通ると、同じシートの中でこれに入れ替わる。
struct ParentAreaView: View {
  var onClose: () -> Void
  /// 操作があったとき（確認の有効な時間を延ばす。D49）。
  var onActivity: () -> Void = {}
  /// 子どもが鍵のカードから「おとなのひとへ」を押して来たとき、開こうとしたもの（D228）。
  /// あれば、購入の項目から始めて、そのものを目立たせる。
  var purchaseIntent: LockTarget?
  @Bindable private var store = ProgressStore.shared
  @State private var selection: ParentPage?
  /// 見ている子（D227）。使っている子（`currentProfileID`）は、ここでは変わらない。最初は使っている子。
  @State private var viewedID: UUID
  /// ほかの子を見ているときの、今週書いた字の数（描くたびに読み直さない）。
  @State private var otherWeek: (id: UUID, characters: Int)?

  init(
    onClose: @escaping () -> Void, onActivity: @escaping () -> Void = {},
    purchaseIntent: LockTarget? = nil
  ) {
    self.onClose = onClose
    self.onActivity = onActivity
    self.purchaseIntent = purchaseIntent
    _viewedID = State(initialValue: ProgressStore.shared.currentProfileID)
    _selection = State(
      initialValue: purchaseIntent != nil ? .purchase : Self.debugPage ?? .records)
  }

  private static var debugPage: ParentPage? {
    #if DEBUG
      // 確かめ用: `-openParent records`（profiles・writing・display・sound・purchase・data・support）で、その項目を開いた状態にする。
      if let name = UserDefaults.standard.string(forKey: "openParent"),
        let page = ParentPage(rawValue: name)
      {
        return page
      }
    #endif
    return nil
  }

  /// 見ている子。消えていたら、使っている子に戻る（D227）。
  private var viewed: UUID {
    store.profiles.profile(viewedID) != nil ? viewedID : store.currentProfileID
  }

  var body: some View {
    NavigationSplitView {
      sidebar
    } detail: {
      NavigationStack {
        detail(selection ?? .records)
          // 読み進めているあいだも、有効な時間を延ばす（D49）。
          .onScrollPhaseChange { _, phase in if phase != .idle { onActivity() } }
          .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
              Button(role: .close, action: onClose)
            }
          }
      }
    }
    .tint(Theme.accent)
    // 項目を変えたときと、中身を動かしたときに、有効な時間を延ばす（D49）。
    // 画面全体に指の見張り（ジェスチャ）は付けない。実機の指は少し動くので、ボタンや項目の押下を取ってしまう（D226）。
    .onChange(of: selection) { _, _ in onActivity() }
  }

  // MARK: - 左の列

  private var sidebar: some View {
    List(selection: $selection) {
      Section { childHeader }
      Section("見る") { row(.records) }
      Section("整える") {
        row(.profiles)
        row(.writing)
        row(.display)
        row(.sound)
      }
      Section("そのほか") {
        row(.purchase)
        row(.data)
        row(.support)
      }
    }
    .navigationTitle("保護者用の画面")
    .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 380)
  }

  private func row(_ page: ParentPage) -> some View {
    NavigationLink(value: page) {
      ParentRowLabel(title: page.title, systemImage: page.systemImage, color: page.color)
    }
  }

  /// 見ている子の名前、今週書いた字の数。子が2人以上なら、名前を押して見る子を選べる（D227）。
  private var childHeader: some View {
    let profile = store.profiles.profile(viewed)
    let name = profile.map { store.parentLabel(of: $0) } ?? String(localized: "お子さま")
    let weekCharacters: Int
    if viewed == store.currentProfileID {
      weekCharacters = store.log.thisWeek(now: Date(), calendar: .current).characters
    } else {
      weekCharacters = otherWeek?.id == viewed ? otherWeek?.characters ?? 0 : 0
    }
    return VStack(alignment: .leading, spacing: 2) {
      if store.profiles.profiles.count >= 2 {
        Menu {
          ForEach(store.profiles.profiles) { child in
            Button {
              viewedID = child.id
              onActivity()
            } label: {
              let label = store.parentLabel(of: child)
              if child.id == viewed {
                Label(label, systemImage: "checkmark")
              } else {
                Text(label)
              }
            }
          }
        } label: {
          HStack(spacing: 6) {
            Text(name).font(.headline)
            Image(systemName: "chevron.up.chevron.down")
              .font(.footnote.weight(.semibold))
          }
        }
        .accessibilityIdentifier("viewChildMenu")
      } else {
        Text(name).font(.headline)
      }
      Text("今週 \(weekCharacters) 字 書きました").font(.subheadline).foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
    .selectionDisabled()
    .task(id: viewed) {
      guard viewed != store.currentProfileID else { return }
      let count = store.log(for: viewed).thisWeek(now: Date(), calendar: .current).characters
      otherWeek = (viewed, count)
    }
  }

  @ViewBuilder
  private func detail(_ page: ParentPage) -> some View {
    switch page {
    case .records:
      LearningRecordView(profileID: viewed, onShowPurchase: { selection = .purchase })
    case .profiles: ProfilesView()
    case .writing: WritingSettingsView(profileID: viewed)
    case .display: DisplaySettingsView(profileID: viewed)
    case .sound: SoundDisplayView()
    case .purchase: PurchaseView(intent: purchaseIntent)
    case .data: DataSettingsView()
    case .support: SupportView()
    }
  }
}

/// 保護者用の標準のシートの中身（D217）。確認 → 保護者用の画面を、同じシートの中で入れ替える。
/// シートの大きさは `.page`（広い）。確認が通ったあとの入れ替えは、ふわっと切り替えるだけ。
struct ParentSheetView: View {
  let gateStore: StoreOf<ParentGateFeature>
  @Binding var showsParentArea: Bool
  /// 鍵のカードから来たとき、開こうとしたもの（D228）。
  var purchaseIntent: LockTarget?
  var onClose: () -> Void

  var body: some View {
    ZStack {
      if showsParentArea {
        ParentAreaView(
          onClose: onClose, onActivity: { gateStore.send(.touched) }, purchaseIntent: purchaseIntent)
          .transition(.opacity)
      } else {
        ParentGateSheet(
          store: gateStore,
          onPassed: { withAnimation(.easeInOut(duration: 0.25)) { showsParentArea = true } },
          onCancel: onClose
        )
        .transition(.opacity)
      }
    }
    .presentationSizing(.page)
    // 保護者用の画面は、下へなぞっても閉じない（右上の × で閉じる。D226）。
    .interactiveDismissDisabled(showsParentArea)
  }
}
