import JudgeKit
import SwiftUI

/// 保護者用の画面の「書く練習」（§3.9・D22・D145・D217）。判定・お手本の速さ・マスの大きさ・筆圧。
struct WritingSettingsView: View {
  @Bindable private var store = ProgressStore.shared

  var body: some View {
    Form {
      Section {
        Picker("判定の厳しさ", selection: $store.preset) {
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
        Toggle("とめ・はね・はらいのヒントを出す", isOn: $store.showsEndingHints)
      } footer: {
        Text("とめ・はね・はらいは、まちがいにはしません（文化庁の考え方）。学校によっては採点することもあるので、気になるときはヒントをオンにしてください。")
      }
      Section {
        Picker("お手本の速さ", selection: $store.modelSpeed) {
          Text("遅い").tag(ProgressStore.ModelSpeed.slow)
          Text("普通").tag(ProgressStore.ModelSpeed.normal)
          Text("速い").tag(ProgressStore.ModelSpeed.fast)
        }
        Toggle("マスを大きくする", isOn: $store.largeGrid)
        Toggle("筆圧を使う", isOn: $store.usesPressure)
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
