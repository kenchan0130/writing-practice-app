import JudgeKit
import RecordKit
import SwiftUI

extension ProgressStore {
  /// 子ごとの設定の1項目を、画面の部品とつなぐ（D227）。読むときは3段で決めた値、書くときはその子の行へ。
  func settingBinding<Value>(
    of id: UUID, get: @escaping (PracticeSettings) -> Value,
    set: @escaping (inout ChildSettings, Value) -> Void
  ) -> Binding<Value> {
    Binding(
      get: { get(self.practiceSettings(of: id)) },
      set: { newValue in self.setSetting(of: id) { set(&$0, newValue) } })
  }

  /// 設定の画面の上に出す「〇〇さんの設定」。
  func settingsTitle(of id: UUID) -> String {
    let name = profiles.profile(id).map { parentLabel(of: $0) } ?? String(localized: "お子さま")
    return String(localized: "\(name)の設定")
  }
}

/// 保護者用の画面の「書く練習」（§3.9・D22・D145・D217・D227）。見ている子の、判定・お手本の速さ・マスの大きさ・筆圧。
struct WritingSettingsView: View {
  /// 見ている子（使っている子とは限らない）。
  var profileID: UUID
  private let store = ProgressStore.shared

  var body: some View {
    Form {
      Section {
        Text(store.settingsTitle(of: profileID))
          .font(.headline)
          .accessibilityIdentifier("settingsChildTitle")
      }
      Section {
        Picker(
          "判定の厳しさ",
          selection: store.settingBinding(
            of: profileID, get: \.preset, set: { $0.judgePreset = $1.rawValue })
        ) {
          ForEach(JudgePreset.allCases, id: \.self) { preset in
            presetRow(preset.title, preset.detail).tag(preset)
          }
        }
        .pickerStyle(.inline)
        .labelsHidden()
      } header: {
        Text("判定の厳しさ")
      } footer: {
        Text("迷ったときは「はじめて」から始めてください。上達したら、この画面でお知らせします。")
      }
      Section {
        Toggle(
          "とめ・はね・はらいのヒントを出す",
          isOn: store.settingBinding(
            of: profileID, get: \.showsEndingHints, set: { $0.showsEndingHints = $1 }))
      } footer: {
        Text("とめ・はね・はらいは、まちがいにはしません（文化庁の考え方）。学校によっては採点することもあるので、気になるときはヒントをオンにしてください。")
      }
      Section {
        Picker(
          "お手本の速さ",
          selection: store.settingBinding(
            of: profileID, get: \.modelSpeed, set: { $0.modelSpeed = $1.rawValue })
        ) {
          Text("遅い").tag(ProgressStore.ModelSpeed.slow)
          Text("普通").tag(ProgressStore.ModelSpeed.normal)
          Text("速い").tag(ProgressStore.ModelSpeed.fast)
        }
        Toggle(
          "マスを大きくする",
          isOn: store.settingBinding(of: profileID, get: \.largeGrid, set: { $0.largeGrid = $1 }))
        Toggle(
          "筆圧を使う",
          isOn: store.settingBinding(
            of: profileID, get: \.usesPressure, set: { $0.usesPressure = $1 }))
      } header: {
        Text("書き方")
      } footer: {
        Text("筆圧を取れるペンでは、筆圧で線の太さを変えます。合否には使いません。")
      }
    }
    .navigationTitle("書く練習")
    .parentDetailWidth()
  }

  /// 判定の段階の名前と、その説明（D22・D84）。
  private func presetRow(_ name: String, _ detail: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(name)
      Text(detail).font(.footnote).foregroundStyle(.secondary)
    }
  }
}
