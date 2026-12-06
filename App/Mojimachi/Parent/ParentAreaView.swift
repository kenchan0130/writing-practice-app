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

/// 保護者用の画面の項目（D116・D217）。左の列の行になる。
enum ParentPage: String, Hashable, CaseIterable {
  case records, profiles, writing, sound, purchase, data, support

  var title: LocalizedStringKey {
    switch self {
    case .records: "学習記録"
    case .profiles: "子どもたち"
    case .writing: "書く練習"
    case .sound: "音と表示"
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
    case .profiles, .writing, .sound: Theme.accent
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
  @Bindable private var store = ProgressStore.shared
  @State private var selection: ParentPage? = {
    #if DEBUG
      // 確かめ用: `-openParent records`（profiles・writing・sound・purchase・data・support）で、その項目を開いた状態にする。
      if let name = UserDefaults.standard.string(forKey: "openParent"),
        let page = ParentPage(rawValue: name)
      {
        return page
      }
    #endif
    return .records
  }()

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
    let notices = wishNotices
    return List(selection: $selection) {
      Section { childHeader }
      if !notices.isEmpty { wishSection(notices) }
      Section("見る") { row(.records) }
      Section("整える") {
        row(.profiles)
        row(.writing)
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

  /// いまの子の名前、今週書いた字の数。
  private var childHeader: some View {
    let name = store.currentProfile.map { store.parentLabel(of: $0) } ?? String(localized: "お子さま")
    let week = store.log.thisWeek(now: Date(), calendar: .current)
    return VStack(alignment: .leading, spacing: 2) {
      Text(name).font(.headline)
      Text("今週 \(week.characters) 字 書きました").font(.subheadline).foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
    .selectionDisabled()
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private func detail(_ page: ParentPage) -> some View {
    switch page {
    case .records: LearningRecordView(onShowPurchase: { selection = .purchase })
    case .profiles: ProfilesView()
    case .writing: WritingSettingsView()
    case .sound: SoundDisplayView()
    case .purchase: PurchaseView()
    case .data: DataSettingsView()
    case .support: SupportView()
    }
  }

  // MARK: - おねがい

  private var wishNotices: [WishNotice] {
    store.wishNotices(isOwned: { item in
      switch LockTarget(wishItem: item) {
      case .script(let script): PurchaseStore.shared.entitlements.isUnlocked(script)
      case .hiraganaWords: PurchaseStore.shared.entitlements.hiraganaWordsOpen
      case nil: false
      }
    })
  }

  /// 子どもの「おねがい」のお知らせ（D54・D116・D160）。いつ押したか（最新の日）だけ出し、回数は出さない。
  /// 行を押すと購入の画面へ。買ったら自動で消える。左へなぞって「確認した」でも消せる（D217）。通知は使わない。
  private func wishSection(_ notices: [WishNotice]) -> some View {
    Section {
      ForEach(notices) { notice in
        Button {
          selection = .purchase
        } label: {
          Label(wishText(notice), systemImage: "heart.fill")
            .foregroundStyle(.primary)
            .symbolRenderingMode(.multicolor)
        }
        .accessibilityIdentifier("wishNotice")
        .swipeActions(edge: .trailing) {
          Button("確認した") { store.dismissWishes(profile: notice.profileID, item: notice.item) }
            .tint(.gray)
        }
        .contextMenu {
          Button("確認した", systemImage: "checkmark") {
            store.dismissWishes(profile: notice.profileID, item: notice.item)
          }
        }
      }
    } header: {
      Text("お子さまからのおねがい")
    } footer: {
      Text("お子さまが鍵のかかった文字を見て、おとなにおねがいしました。購入するかどうかは、保護者の方が決めてください。左へなぞると消せます。")
    }
  }

  /// 「はなちゃんが、カタカナをやりたがっています（11月15日）」。日付だけ出し、回数や時刻は出さない。
  private func wishText(_ notice: WishNotice) -> String {
    let name =
      store.profiles.profile(notice.profileID)?.displayName
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let who = name.isEmpty ? String(localized: "お子さま") : name
    let item = LockTarget(wishItem: notice.item)?.wishTitle ?? notice.item
    let date = notice.date.formatted(.dateTime.month().day())
    return String(localized: "\(who)が、\(item)をやりたがっています（\(date)）")
  }
}

/// 保護者用の標準のシートの中身（D217）。確認 → 保護者用の画面を、同じシートの中で入れ替える。
/// シートの大きさは `.page`（広い）。確認が通ったあとの入れ替えは、ふわっと切り替えるだけ。
struct ParentSheetView: View {
  let gateStore: StoreOf<ParentGateFeature>
  @Binding var showsParentArea: Bool
  var onClose: () -> Void

  var body: some View {
    ZStack {
      if showsParentArea {
        ParentAreaView(onClose: onClose, onActivity: { gateStore.send(.touched) })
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
