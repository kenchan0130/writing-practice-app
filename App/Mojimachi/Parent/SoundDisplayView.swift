import PracticeKit
import SwiftUI

/// 保護者用の画面の「表示」（§3.9・D217・D227）。見ている子の、主人公と字幕。
struct DisplaySettingsView: View {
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
          "いっしょに かく ともだち",
          selection: store.settingBinding(
            of: profileID, get: \.mainCharacter, set: { $0.mainCharacter = $1.rawValue })
        ) {
          ForEach(MainCharacter.allCases, id: \.self) { Text($0.name).tag($0) }
        }
        .pickerStyle(.segmented)
      } header: {
        Text("主人公")
      } footer: {
        Text("子どもの画面に出てくるキャラクターです。子どもが自分で選ぶこともできます。")
      }
      Section {
        Toggle(
          "字幕（吹き出し）を表示",
          isOn: store.settingBinding(
            of: profileID, get: \.showsSubtitles, set: { $0.showsSubtitles = $1 }))
      } header: {
        Text("表示")
      }
    }
    .navigationTitle("表示")
    .parentDetailWidth()
  }
}

/// 保護者用の画面の「この iPad の音」（§3.9・§5.3・D217・D227）。この iPad ぜんたいの音の大きさ。
/// 子どもごとの設定ではない。
struct SoundDisplayView: View {
  @Bindable private var store = ProgressStore.shared

  var body: some View {
    Form {
      Section {
        volume(String(localized: "声"), $store.voiceVolume) {
          VoicePlayer.shared.speak(.onboardingHello)
        }
        volume(String(localized: "効果音"), $store.effectVolume) {
          SoundPlayer.shared.play(.sparkle)
        }
        Toggle("すべての音を消す", isOn: $store.quietMode)
      } header: {
        Text("音")
      } footer: {
        Text("この iPad で使うすべての子どもに同じです。オンにすると、声も効果音もすべて止めます。iPad が消音のときも、音は出ません。つまみを離すと、その大きさで1回鳴らします。")
      }
    }
    .navigationTitle("この iPad の音")
    .parentDetailWidth()
  }

  private func volume(_ title: String, _ value: Binding<Double>, preview: @escaping () -> Void)
    -> some View
  {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
      Slider(value: value, in: 0...1) {
        Text("\(title)の音量")
      } minimumValueLabel: {
        Image(systemName: "speaker.fill").foregroundStyle(.secondary)
      } maximumValueLabel: {
        Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
      } onEditingChanged: { editing in
        if !editing { preview() }
      }
      .disabled(store.quietMode)
    }
    .padding(.vertical, 2)
  }
}
