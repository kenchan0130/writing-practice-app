import RecordKit
import SwiftUI

/// 保護者用の画面の「子どもたち」（D16・D19・§5.3・D217）。
/// 行を押すと編集。左へなぞる（または長押し）と、いつも使う子にする・記録をリセット・削除。
struct ProfilesView: View {
  @Bindable private var store = ProgressStore.shared
  @State private var editing: Profile?
  @State private var resetTarget: Profile?
  @State private var deleteTarget: Profile?

  var body: some View {
    Form {
      Section {
        ForEach(store.profiles.profiles) { profile in
          Button {
            editing = profile
          } label: {
            HStack(spacing: 16) {
              Text(store.parentLabel(of: profile))
              Spacer()
              if profile.id == store.currentProfileID {
                Text("いつも使う子").font(.subheadline).foregroundStyle(.secondary)
              }
              Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(.rect)
          }
          .foregroundStyle(.primary)
          .swipeActions(edge: .trailing, allowsFullSwipe: false) { actions(profile) }
          .swipeActions(edge: .leading) {
            if profile.id != store.currentProfileID {
              Button("いつも使う子にする", systemImage: "star.fill") {
                store.switchProfile(to: profile.id)
              }
              .tint(Theme.accent)
            }
          }
          .contextMenu {
            if profile.id != store.currentProfileID {
              Button("いつも使う子にする", systemImage: "star") { store.switchProfile(to: profile.id) }
            }
            Button("記録をリセット", systemImage: "arrow.counterclockwise", role: .destructive) {
              resetTarget = profile
            }
            if store.profiles.profiles.count > 1 {
              Button("削除", systemImage: "trash", role: .destructive) { deleteTarget = profile }
            }
          }
        }
        if store.profiles.canAdd {
          Button("子どもを追加", systemImage: "plus") {
            let used = Set(store.profiles.profiles.map(\.face))
            let face = ProgressStore.faces.first { !used.contains($0) } ?? ProgressStore.faces[0]
            editing = Profile(name: "", face: face)
          }
        }
      } footer: {
        Text("6人まで登録できます。記録は子どもごとに分けて保存します。左へなぞるか長押しすると、いつも使う子にする・記録のリセット・削除ができます。")
      }
      Section {
        Toggle("子どもの切り替えに確認を求める", isOn: $store.confirmsProfileSwitch)
      } footer: {
        Text("オンにすると、子どもを切り替えるときに保護者用の確認が出ます。")
      }
    }
    .navigationTitle("子どもたち")
    .parentDetailWidth()
    .sheet(item: $editing) { profile in
      NavigationStack {
        ProfileEditor(
          profile: profile, isNew: store.profiles.profile(profile.id) == nil,
          onDone: { editing = nil })
      }
      .tint(Theme.accent)
      .presentationSizing(.form)
      .pausesParentTimeout()
    }
    .confirmationDialog(
      resetTarget.map { String(localized: "\(name(of: $0))の記録を消しますか？") } ?? "",
      isPresented: Binding(get: { resetTarget != nil }, set: { if !$0 { resetTarget = nil } }),
      titleVisibility: .visible, presenting: resetTarget
    ) { profile in
      Button("記録をリセット", role: .destructive) {
        Task {
          if await DeviceAuth.confirmIfRequired() { store.resetRecords(of: profile.id) }
        }
      }
      Button("キャンセル", role: .cancel) {}
    } message: { _ in
      Text("この子の学習記録・文字の地図・アルバムが消えます。設定とまちは残ります。元に戻せません。")
    }
    .confirmationDialog(
      deleteTarget.map { String(localized: "\(name(of: $0))を削除しますか？") } ?? "",
      isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }),
      titleVisibility: .visible, presenting: deleteTarget
    ) { profile in
      Button("削除", role: .destructive) {
        Task {
          if await DeviceAuth.confirmIfRequired() { store.deleteProfile(profile.id) }
        }
      }
      Button("キャンセル", role: .cancel) {}
    } message: { _ in
      Text("この子の記録とまちも消えます。元に戻せません。")
    }
  }

  private func name(of profile: Profile) -> String { store.parentLabel(of: profile) }

  /// なぞったときの操作（赤い字の「削除」は確認を出す）。
  @ViewBuilder
  private func actions(_ profile: Profile) -> some View {
    if store.profiles.profiles.count > 1 {
      Button("削除", systemImage: "trash", role: .destructive) { deleteTarget = profile }
    }
    Button("記録をリセット", systemImage: "arrow.counterclockwise") { resetTarget = profile }
      .tint(.orange)
  }
}

/// プロフィールの追加・編集（`.form` のシート。消す操作は一覧のほうへ移した。D217）。
private struct ProfileEditor: View {
  @State var profile: Profile
  var isNew: Bool
  var onDone: () -> Void
  private let store = ProgressStore.shared

  var body: some View {
    Form {
      Section {
        TextField(
          "呼び名", text: $profile.name,
          prompt: Text("ひらがなで（例: ゆうと）")
        )
        .submitLabel(.done)
        Picker("呼び名の敬称", selection: $profile.honorific) {
          ForEach(Profile.Honorific.allCases, id: \.self) { h in
            Text(h == .none ? String(localized: "なし") : h.suffix).tag(h)
          }
        }
        .pickerStyle(.segmented)
      } header: {
        Text("呼び名")
      } footer: {
        if !profile.displayName.isEmpty {
          Text("画面では「\(profile.displayName)」と出ます（声では読みません）。")
        }
      }
      Section {
        Picker("利き手", selection: $profile.handedness) {
          Text("左").tag(Profile.Handedness.left)
          Text("右").tag(Profile.Handedness.right)
        }
      }
    }
    .navigationTitle(isNew ? Text("子どもを追加") : Text("子どもの設定"))
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("キャンセル", role: .cancel, action: onDone)
      }
      ToolbarItem(placement: .confirmationAction) {
        Button {
          if isNew { store.addProfile(profile) } else { store.updateProfile(profile) }
          onDone()
        } label: {
          Text(isNew ? String(localized: "追加") : String(localized: "保存"))
        }
      }
    }
  }
}

extension ProgressStore {
  /// 子どもの画面で子どもを呼ぶ名前（D219）。呼び名がなければ「こども 1」（`parentLabel` と同じ並び順の番号）。
  func childLabel(of profile: Profile) -> String {
    let name = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    if !name.isEmpty { return name }
    let index = profiles.profiles.firstIndex { $0.id == profile.id } ?? profiles.profiles.count
    return String(localized: "こども \(index + 1)")
  }

  /// 保護者用の画面で子どもを呼ぶ名前（D217）。顔の絵は出さないので、呼び名だけで見分ける。
  /// 呼び名がなければ「なまえ なし 1」（並び順の番号）。
  func parentLabel(of profile: Profile) -> String {
    let name = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    if !name.isEmpty { return name }
    let index = profiles.profiles.firstIndex { $0.id == profile.id } ?? profiles.profiles.count
    return String(localized: "なまえ なし \(index + 1)")
  }
}

/// 子どもの画面の、使う子を選ぶダイアログ（D155・D219）。顔の絵は使わず、呼び名の大きなボタンを並べる。
/// いまの子には、しるし（チェック）を付ける。押せる部分は 104pt 以上（D101）。
struct ProfilePicker: View {
  var onPick: (UUID) -> Void
  private let store = ProgressStore.shared

  var body: some View {
    VStack(spacing: 24) {
      Text("だれが かく？").font(.ui(36, bold: true)).foregroundStyle(Theme.ink)
      // 4人以上は2列にして、横向きでも収める。それでも入らないときは、中だけ すべる。
      let wide = store.profiles.profiles.count > 3
      ScrollView {
        LazyVGrid(
          columns: Array(
            repeating: GridItem(.flexible(), spacing: 16), count: wide ? 2 : 1),
          spacing: 16
        ) {
          ForEach(store.profiles.profiles) { profile in
            let current = profile.id == store.currentProfile?.id
            let name = store.childLabel(of: profile)
            Button {
              onPick(profile.id)
            } label: {
              HStack(spacing: 12) {
                Text(name)
                  .font(.ui(32, bold: true))
                  .foregroundStyle(Theme.ink)
                  .lineLimit(1)
                  .minimumScaleFactor(0.6)
                if current {
                  Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(Theme.ink)
                    .accessibilityHidden(true)
                }
              }
              .padding(.horizontal, 32)
              .frame(maxWidth: .infinity, minHeight: 104)
              .background(
                current ? Theme.ink.opacity(0.1) : Color.white, in: .capsule
              )
              .overlay { Capsule().stroke(Theme.ink.opacity(current ? 0.6 : 0.15), lineWidth: 3) }
              .contentShape(.capsule)
            }
            .buttonStyle(.childPress)
            .accessibilityLabel(name)
            .accessibilityAddTraits(current ? .isSelected : [])
            .accessibilityIdentifier("profilePick-\(profile.id.uuidString)")
          }
        }
        .padding(4)
      }
      .scrollBounceBehavior(.basedOnSize)
      .frame(maxWidth: wide ? 760 : 420, maxHeight: 440)
    }
  }
}
