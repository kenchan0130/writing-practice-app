import SwiftUI

/// 保護者用の画面の「音と表示」（§3.9・§5.3・D217）。音の大きさと字幕。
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
        Text("オンにすると、声も効果音もすべて止めます。iPad が消音のときも、音は出ません。つまみを離すと、その大きさで1回鳴らします。")
      }
      Section {
        Toggle("字幕（吹き出し）を表示", isOn: $store.showsSubtitles)
      } header: {
        Text("表示")
      }
    }
    .navigationTitle("音と表示")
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
