import SwiftUI

/// 保護者用の画面の「データとプライバシー」（D63・D116・§6.3・D217）。同期の状態は保護者用の画面にだけ出す。
/// 旧「学習記録の管理」と「安心のための設定」を1つにした。
struct DataSettingsView: View {
  @Bindable private var store = ProgressStore.shared
  @State private var resetDone = false
  @State private var confirmsResetAll = false
  @State private var confirmsCloudDelete = false

  /// 「iCloud のデータを消す」を出す条件（署名ありのビルドで、iCloud が使えるとき。D85）。
  /// 同じ Apple アカウントのどの iPad からでも消せる（家族の共有は作らない。D148）。
  private var canDeleteICloudData: Bool {
    RecordStore.hasCloudEntitlement && !RecordStore.isLocalOnlyRun
      && store.accountState == .available
  }

  private static func format(_ date: Date?) -> String? {
    date?.formatted(date: .abbreviated, time: .shortened)
  }

  private var accountText: String {
    if !RecordStore.hasCloudEntitlement { return String(localized: "このビルドでは iCloud を使いません") }
    switch store.accountState {
    case .checking: return String(localized: "確かめています")
    case .available: return String(localized: "サインイン済み")
    case .noAccount: return String(localized: "サインインしていません")
    case .restricted: return String(localized: "使えません（制限されています）")
    case .temporarilyUnavailable: return String(localized: "今は使えません")
    case .unknown: return String(localized: "確かめられません")
    }
  }

  private var problemMessage: String? {
    switch store.accountState {
    case .noAccount:
      return String(localized: "iCloud にサインインしていないため、同期できません。設定アプリでサインインしてください。")
    case .restricted:
      return String(localized: "この iPad では iCloud が制限されているため、同期できません。")
    default: break
    }
    switch store.syncProblem {
    case .notSignedIn?: return String(localized: "iCloud にサインインしていないため、同期できません。設定アプリでサインインしてください。")
    case .quotaExceeded?:
      return String(localized: "iCloud の空き容量が足りないため、同期できません。記録はこの iPad に保存しています。")
    case .other?: return String(localized: "iCloud との同期がうまくいっていません。しばらくしてからもう一度試します。")
    case nil: return nil
    }
  }

  private var syncFooter: String {
    if store.accountState == .noAccount {
      return String(
        localized:
          "いまは、記録をこの iPad の中だけに保存しています。iCloud にサインインすると、同期できるようになります。同期をオンにしたまま iCloud からサインアウトしたり、別のアカウントに切り替えたりすると、この iPad の中の記録が消えることがあります（iCloud にあるぶんは、元のアカウントでサインインすると戻ります）。"
      )
    }
    if store.syncsWithICloud != store.isSyncRunning {
      return String(localized: "同期の切り替えは、次にアプリを開いたときから効きます。オフにしても、この iPad と iCloud の記録は残ります。")
    }
    return store.isSyncRunning
      ? String(localized: "記録は iCloud で同期しています。オフにしても、この iPad と iCloud の記録は残ります。")
      : String(localized: "同期はオフです。記録はこの iPad の中だけに保存しています。オンに戻すと、この iPad の記録を iCloud に上げます。")
  }

  /// iCloud の同期を切り替えられるか（サインインしていない・制限されているときは切り替えられない）。
  private var canToggleSync: Bool {
    RecordStore.hasCloudEntitlement && store.accountState != .noAccount
      && store.accountState != .restricted
  }

  /// 同期の状態の1行。
  private var syncStatus: String {
    if !RecordStore.hasCloudEntitlement { return String(localized: "この iPad の中だけに保存しています") }
    if !store.syncsWithICloud { return String(localized: "同期はオフです") }
    if let date = Self.format(store.lastExported) {
      return String(localized: "同期しています・最後は \(date)")
    }
    return String(localized: "同期しています")
  }

  var body: some View {
    Form {
      notices
      Section {
        Toggle("iCloud で同期", isOn: $store.syncsWithICloud)
          .disabled(!canToggleSync)
        LabeledContent("状態") { Text(syncStatus).multilineTextAlignment(.trailing) }
        if let message = problemMessage {
          Label(message, systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
        }
        if RecordStore.lastError != nil {
          Label(
            "保存に失敗したことがあります。iPad の空き容量を確かめてください。",
            systemImage: "exclamationmark.triangle.fill"
          )
          .symbolRenderingMode(.multicolor)
        }
        DisclosureGroup("くわしく見る") {
          LabeledContent("iCloud") { Text(accountText) }
          LabeledContent("最後に iCloud に保存した時間") {
            Text(Self.format(store.lastExported) ?? String(localized: "まだ"))
          }
          if let imported = Self.format(store.lastImported) {
            LabeledContent("最後に iCloud から取り込んだ時間") { Text(imported) }
          }
          LabeledContent("最後にこの iPad に保存した時間") {
            Text(Self.format(store.lastSaved) ?? String(localized: "この起動ではまだ"))
          }
          LabeledContent("保存している記録") { Text("\(store.savedRowCount) 件") }
        }
      } header: {
        Text("同期")
      } footer: {
        Text(syncFooter)
      }
      Section {
        Toggle("iPad のパスコードも求める", isOn: $store.requiresDeviceAuth)
      } header: {
        Text("プライバシーと安心")
      } footer: {
        if DeviceAuth.isAvailable {
          Text("お子さまの指や顔が iPad に登録されていると、お子さまでも通れます。")
        } else {
          Text("この iPad にはパスコードが設定されていないので、かけ算だけで通ります。iPad の設定アプリでパスコードを設定すると使えます。")
        }
      }
      Section {
        Text(
          "アプリが落ちたときだけ、落ちた場所・アプリの版・iPadOS の版・iPad の種類を、品質を直すために送ります。名前・記録・子どもが書いた線・端末の ID は送りません。くわしくはプライバシーポリシーをごらんください。"
        )
        .font(.footnote)
      } header: {
        Text("不具合の情報")
      }
      destructive
    }
    .navigationTitle("データとプライバシー")
    .parentDetailWidth()
    .sensoryFeedback(.success, trigger: resetDone)
    .task { await store.refreshAccountState() }
  }

  // MARK: - 大事な知らせ（上に出す）

  @ViewBuilder
  private var notices: some View {
    if let fallback = store.openFallback {
      switch fallback {
      case .localOnly:
        noticeCard(
          title: "この iPad の中だけに保存しています", systemImage: "info.circle.fill", tint: .blue,
          message: "iCloud につなげて保存先を開けなかったため、この iPad の中だけに保存しています。記録は残ります。アプリを開き直すと、もう一度つなげます。",
          date: nil, dismiss: nil)
      case .memoryOnly:
        noticeCard(
          title: "保存先を開けませんでした", systemImage: "xmark.octagon.fill", tint: .red,
          message: "この iPad の保存先を開けませんでした。いまの記録は、アプリを閉じると消えます。iPad の空き容量を確かめて、アプリを開き直してください。",
          date: nil, dismiss: nil)
      }
    }
    if let notice = store.accountNotice {
      switch notice {
      case .changed:
        noticeCard(
          title: "iCloud のアカウントが変わりました", systemImage: "exclamationmark.triangle.fill",
          tint: .yellow,
          message:
            "iCloud のアカウントが前と変わりました。そのため、前のアカウントで同期していたこの iPad の記録が、見えなくなっていることがあります。iCloud に同期していたぶんは、前のアカウントの iCloud に残っています。前のアカウントでサインインし直すと戻ります。",
          date: Self.format(store.accountNoticeDate), dismiss: { store.dismissAccountNotice() })
      case .signedOut:
        noticeCard(
          title: "iCloud からサインアウトしました", systemImage: "exclamationmark.triangle.fill",
          tint: .yellow,
          message:
            "iCloud からサインアウトしました。同期をオンにしたままサインアウトすると、次にアプリを開いたとき、この iPad の中の記録が見えなくなることがあります。iCloud に同期していたぶんは iCloud に残っているので、同じアカウントでサインインし直すと戻ります。",
          date: Self.format(store.accountNoticeDate), dismiss: { store.dismissAccountNotice() })
      case .dataMissing:
        noticeCard(
          title: "前の記録が見つかりません", systemImage: "exclamationmark.triangle.fill", tint: .yellow,
          message:
            "この iPad の中に、前にあった記録が見つかりませんでした。iCloud からのサインアウトやアカウントの切り替えで、消えた可能性があります。記録は iCloud に残っていることがあります。前のアカウントでサインインすると、あとから戻ります。",
          date: Self.format(store.accountNoticeDate), dismiss: { store.dismissAccountNotice() })
      }
    }
    if let notice = store.cloudDeletedNotice {
      noticeCard(
        title: "ほかの iPad が iCloud のデータを消しました", systemImage: "exclamationmark.triangle.fill",
        tint: .yellow,
        message: "ほかの iPad が iCloud のデータを消したため、この iPad の同期をオフにしました。この iPad の記録は残っています。",
        date: Self.format(notice), dismiss: { store.dismissCloudDeletedNotice() })
    }
  }

  /// 絵つきの知らせのカード。大事な知らせを、ふつうの行に埋もれさせない（D217）。
  private func noticeCard(
    title: LocalizedStringKey, systemImage: String, tint: Color, message: LocalizedStringKey,
    date: String?, dismiss: (() -> Void)?
  ) -> some View {
    Section {
      HStack(alignment: .top, spacing: 14) {
        Image(systemName: systemImage)
          .font(.title)
          .foregroundStyle(tint)
        VStack(alignment: .leading, spacing: 6) {
          Text(title).font(.headline)
          Text(message).font(.subheadline)
          if let date { Text(date).font(.footnote).foregroundStyle(.secondary) }
        }
      }
      .padding(.vertical, 4)
      if let dismiss {
        Button("わかりました", action: dismiss)
          .frame(maxWidth: .infinity)
          .fontWeight(.semibold)
      }
    }
  }

  // MARK: - 消す操作

  @ViewBuilder
  private var destructive: some View {
    if canDeleteICloudData {
      Section {
        Button("iCloud のデータを消す", role: .destructive) { confirmsCloudDelete = true }
          .destructiveConfirmation(
            "iCloud のデータを消しますか？", isPresented: $confirmsCloudDelete,
            message:
              "先にこの iPad の同期をオフにして、iCloud にあるもじまちのデータを消します。この iPad の中の記録は残ります。ほかの iPad の記録も消えることがあります。元に戻せません。",
            actionTitle: "iCloud のデータを消す"
          ) {
            Task { await store.deleteICloudData() }
          }
        switch store.cloudDeleteState {
        case .idle: EmptyView()
        case .deleting:
          HStack(spacing: 10) {
            ProgressView()
            Text("消しています…").foregroundStyle(.secondary)
          }
        case .done:
          Label(
            "iCloud のデータを消しました。この iPad の同期はオフです。この iPad の記録は残っています。",
            systemImage: "checkmark.circle.fill"
          )
          .foregroundStyle(.secondary)
        case .failed:
          Label(
            "iCloud のデータを消せませんでした。しばらくしてからもう一度試してください。この iPad の同期はオフです。",
            systemImage: "exclamationmark.triangle.fill"
          )
          .symbolRenderingMode(.multicolor)
          .foregroundStyle(.red)
        }
      } footer: {
        Text("ほかの iPad は、次に開いたときに保護者用の画面で知らせて、同期をオフにします。")
      }
    }
    Section {
      Button("全員の記録をリセット", role: .destructive) { confirmsResetAll = true }
        .destructiveConfirmation(
          "全員の学習記録を消しますか？", isPresented: $confirmsResetAll,
          message: "子ども全員の学習記録・文字の地図・アルバムが消えます。設定とまちは残ります。元に戻せません。",
          actionTitle: "全員の記録をリセット"
        ) {
          store.resetAllRecords()
          resetDone = true
        }
      if resetDone {
        Label("全員の記録をリセットしました。設定とまちは残っています。", systemImage: "checkmark.circle.fill")
          .foregroundStyle(.secondary)
      }
    } footer: {
      Text("1人だけリセットするときは「子どもたち」から。")
    }
  }
}
