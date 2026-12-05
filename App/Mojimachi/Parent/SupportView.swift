import StoreKit
import SupportKit
import SwiftUI
import UIKit

/// 保護者用の画面の「サポート」（D124・§5.3）。フォームやページは Safari で開く（D193）。
struct SupportView: View {
  @Environment(\.requestReview) private var requestReview

  var body: some View {
    Form {
      Section {
        formLink("この判定はおかしい", kind: .judge, detail: judgeDetail)
        formLink("ご意見", kind: .opinion)
        formLink("施設でお使いの方へ", kind: .facility)
      } header: {
        Text("お問い合わせ")
      } footer: {
        Text("お問い合わせのフォームを Safari で開きます。調べるために、アプリの版と iPadOS の版を入れておきます。")
      }
      Section {
        externalLink("サポートページ", destination: PublicPages.support)
        externalLink(
          "プライバシーポリシー",
          destination: AppLanguage.isEnglish ? PublicPages.privacyEnglish : PublicPages.privacy)
        // ライセンスと出どころは、iOS の「設定」アプリの もじまち のページに出す（D196）。
        Button {
          openAppSettings()
        } label: {
          linkLabel("このアプリについて", systemImage: "arrow.up.forward.app")
        }
        Button("アプリを評価する") { requestReview() }
      }
      Section {
        LabeledContent("バージョン", value: appVersion)
      }
    }
    .foregroundStyle(.primary)
    .navigationTitle("サポート")
    .parentDetailWidth()
  }

  /// 外へ出る行。字は黒、右に矢印（D217）。
  private func linkLabel(_ title: LocalizedStringKey, systemImage: String = "arrow.up.right")
    -> some View
  {
    HStack {
      Text(title).foregroundStyle(.primary)
      Spacer()
      Image(systemName: systemImage).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
    }
  }

  private func externalLink(_ title: LocalizedStringKey, destination: URL) -> some View {
    Link(destination: destination) { linkLabel(title) }
  }

  /// 「設定」アプリの もじまち のページ（ライセンス）を開く。ブラウザでは開かない（D196）。
  private func openAppSettings() {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    UIApplication.shared.open(url)
  }

  /// 判定の報告に添える、最後の設定。
  private var judgeDetail: String {
    "設定: \(ProgressStore.shared.preset.rawValue)"
  }

  /// フォームに入れる、アプリの版（例 "1.0 (27)"）。
  private var appVersion: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? ""
    let build = info?["CFBundleVersion"] as? String ?? ""
    return build.isEmpty ? version : "\(version) (\(build))"
  }

  private func formLink(_ title: LocalizedStringKey, kind: FeedbackForm.Kind, detail: String? = nil)
    -> some View
  {
    externalLink(
      title,
      destination: FeedbackForm.url(
        kind: kind,
        context: FeedbackForm.Context(
          appVersion: appVersion, os: "iPadOS \(UIDevice.current.systemVersion)", detail: detail)))
  }
}
