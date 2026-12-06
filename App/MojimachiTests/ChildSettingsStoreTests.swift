import Foundation
import JudgeKit
import PracticeKit
import RecordKit
import Testing

@testable import Mojimachi

/// 練習の設定は、子どもごと（D227）。音の大きさなどは、この iPad ぜんたい。
@Suite("子どもごとの設定", .serialized)
@MainActor
struct ChildSettingsStoreTests {
  private func makeDefaults() -> UserDefaults {
    UserDefaults(suiteName: "ChildSettingsStoreTests-\(UUID().uuidString)")!
  }

  /// 名前のある子を1人保存して、もう1人足した状態。
  private func makeStore(
    defaults: UserDefaults? = nil
  ) -> (store: ProgressStore, records: RecordStore, first: UUID, second: UUID) {
    let defaults = defaults ?? makeDefaults()
    let records = RecordStore(url: nil, defaults: defaults)
    let store = ProgressStore(records: records, defaults: defaults)
    var first = store.currentProfile!
    first.name = "ゆうと"
    store.updateProfile(first)
    let second = Profile(name: "はな", honorific: .chan, face: ProgressStore.faces[1])
    #expect(store.addProfile(second))
    return (store, records, first.id, second.id)
  }

  @Test("子どもを切り替えると、判定とお手本の速さが、その子のものになる")
  func switchingChangesSettings() {
    let (store, _, first, second) = makeStore()
    store.preset = .kicchiri
    store.modelSpeed = .slow
    store.largeGrid = true
    store.mainCharacter = .hira
    store.switchProfile(to: second)
    #expect(store.preset == .hajimete)
    #expect(store.modelSpeed == .normal)
    #expect(!store.largeGrid)
    #expect(store.mainCharacter == .ton)
    store.preset = .shikkari
    store.switchProfile(to: first)
    #expect(store.preset == .kicchiri)
    #expect(store.modelSpeed == .slow)
    #expect(store.largeGrid)
    #expect(store.mainCharacter == .hira)
    store.switchProfile(to: second)
    #expect(store.preset == .shikkari)
  }

  @Test("設定は保存先に書かれ、読み直しても残る")
  func persistsToTheStore() {
    let (store, records, first, second) = makeStore()
    store.preset = .naretekita
    store.showsEndingHints = false
    store.usesPressure = false
    store.showsSubtitles = false
    let saved = records.loadProfiles().first { $0.id == first }
    #expect(saved?.settings.judgePreset == "naretekita")
    #expect(saved?.settings.showsEndingHints == false)
    #expect(saved?.settings.usesPressure == false)
    #expect(saved?.settings.showsSubtitles == false)
    // 最初の子は、保存するときに、決めていない項目が最初の値で埋まる
    #expect(saved?.settings.largeGrid == false)
    #expect(records.loadProfiles().first { $0.id == second }?.settings.judgePreset == "hajimete")
    store.reloadFromStore()
    #expect(store.preset == .naretekita)
    #expect(!store.showsEndingHints)
  }

  @Test("保護者用の画面でほかの子の設定を変えても、使っている子は変わらない")
  func viewingAnotherChildDoesNotChangeThePlayingChild() {
    let (store, _, first, second) = makeStore()
    #expect(store.currentProfileID == first)
    store.setSetting(of: second) {
      $0.judgePreset = "kicchiri"
      $0.modelSpeed = "fast"
    }
    #expect(store.currentProfileID == first)
    #expect(store.preset == .hajimete)
    #expect(store.modelSpeed == .normal)
    #expect(store.practiceSettings(of: second).preset == .kicchiri)
    #expect(store.practiceSettings(of: second).modelSpeed == .fast)
    // ほかの子の記録を読んでも、使っている子の記録は変わらない
    store.record(
      CharacterRecord(date: Date(), characterID: "hira.3042", stage: .nazoru, passed: true))
    #expect(store.log(for: second).characters.isEmpty)
    #expect(store.log(for: first).characters.count == 1)
    #expect(store.currentProfileID == first)
  }

  @Test("前の版の行（設定の値がない）は、この iPad の前の全体の値で読む。読んだだけでは書かない")
  func oldRowsUseLegacyValues() {
    let defaults = makeDefaults()
    defaults.set("shikkari", forKey: "preset")
    defaults.set("slow", forKey: "modelSpeed")
    defaults.set(true, forKey: "largeGrid")
    defaults.set(false, forKey: "usesPressure")
    defaults.set(false, forKey: "showsEndingHints")
    defaults.set(false, forKey: "showsSubtitles")
    defaults.set("run", forKey: "mainCharacter")
    let records = RecordStore(url: nil, defaults: defaults)
    #expect(records.insert(Profile(name: "ゆうと", face: "a")))
    let store = ProgressStore(records: records, defaults: defaults)
    #expect(store.preset == .shikkari)
    #expect(store.modelSpeed == .slow)
    #expect(store.largeGrid)
    #expect(!store.usesPressure)
    #expect(!store.showsEndingHints)
    #expect(!store.showsSubtitles)
    #expect(store.mainCharacter == .run)
    // 読んだだけでは、行に値を書かない
    #expect(records.loadProfiles().allSatisfy { $0.settings.isEmpty })
    // 1つ変えたら、その1つだけ書く。ほかは前の値のまま
    store.preset = .hajimete
    let saved = records.loadProfiles()[0].settings
    #expect(saved.judgePreset == "hajimete")
    #expect(saved.modelSpeed == nil)
    #expect(store.modelSpeed == .slow)
  }

  @Test("何も無い（新しい iPad）なら、最初の値")
  func defaultsWithoutAnything() {
    let defaults = makeDefaults()
    let store = ProgressStore(
      records: RecordStore(url: nil, defaults: defaults), defaults: defaults)
    #expect(store.preset == .hajimete)
    #expect(store.showsEndingHints)
    #expect(store.modelSpeed == .normal)
    #expect(!store.largeGrid)
    #expect(store.usesPressure)
    #expect(store.showsSubtitles)
    #expect(store.mainCharacter == .ton)
  }

  @Test("新しい子は、前の iPad の値ではなく、最初の値で始まる")
  func newChildGetsDefaults() {
    let defaults = makeDefaults()
    defaults.set("kicchiri", forKey: "preset")
    defaults.set("hira", forKey: "mainCharacter")
    let records = RecordStore(url: nil, defaults: defaults)
    #expect(records.insert(Profile(name: "ゆうと", face: "a")))
    let store = ProgressStore(records: records, defaults: defaults)
    let newChild = Profile(name: "はな", face: "b")
    #expect(store.addProfile(newChild))
    #expect(store.preset == .kicchiri)
    #expect(store.practiceSettings(of: newChild.id).preset == .hajimete)
    #expect(store.practiceSettings(of: newChild.id).mainCharacter == .ton)
    store.switchProfile(to: newChild.id)
    #expect(store.preset == .hajimete)
  }

  @Test("名前などを直しても、設定は消えない（古い写しで上書きしない）")
  func updateProfileKeepsSettings() {
    let (store, records, first, _) = makeStore()
    var stale = store.profiles.profile(first)!
    store.preset = .kicchiri
    stale.name = "ゆうた"
    store.updateProfile(stale)
    #expect(store.preset == .kicchiri)
    #expect(records.loadProfiles().first { $0.id == first }?.settings.judgePreset == "kicchiri")
  }

  @Test("子を消したとき、見ていた子は使っている子に戻れる")
  func deletedChild() {
    let (store, _, first, second) = makeStore()
    store.deleteProfile(second)
    #expect(store.profiles.profile(second) == nil)
    // 消えた子の設定は、最初の値（画面は使っている子へ戻る）
    #expect(store.practiceSettings(of: second).preset == .hajimete)
    #expect(store.currentProfileID == first)
  }

  @Test("音の大きさは、この iPad ぜんたい。子どもを切り替えても同じ")
  func volumeIsPerDevice() {
    let (store, _, _, second) = makeStore()
    store.voiceVolume = 0.3
    store.quietMode = true
    store.switchProfile(to: second)
    #expect(store.voiceVolume == 0.3)
    #expect(store.quietMode)
  }

  @Test("ほかの iPad の新しい設定を、古い写しで上書きしない。名前を直しても設定の列に触らない")
  func staleCopyDoesNotOverwriteNewerSettings() {
    let (store, records, first, _) = makeStore()
    // ほかの iPad が、判定を「きっちり」にした（この iPad の画面は、まだ知らない）
    records.updateSettings(profile: first, patch: ChildSettings(judgePreset: "kicchiri"))
    #expect(store.preset == .hajimete)
    // この iPad で別の項目を変えても、判定は上書きしない
    store.largeGrid = true
    var row = records.loadProfiles().first { $0.id == first }!.settings
    #expect(row.judgePreset == "kicchiri")
    #expect(row.largeGrid == true)
    // 名前を直しても、設定の列には触らない
    records.updateSettings(profile: first, patch: ChildSettings(modelSpeed: "fast"))
    var stale = store.profiles.profile(first)!
    stale.name = "ゆうた"
    store.updateProfile(stale)
    row = records.loadProfiles().first { $0.id == first }!.settings
    #expect(row.modelSpeed == "fast")
    #expect(row.judgePreset == "kicchiri")
  }

  @Test("最初の子（まだ保存していない）も、設定を変えたら保存する。決めていない項目は前の iPad の値で埋める")
  func firstChildIsPersistedOnSettingChange() {
    let defaults = makeDefaults()
    defaults.set("shikkari", forKey: "preset")
    let records = RecordStore(url: nil, defaults: defaults)
    let store = ProgressStore(records: records, defaults: defaults)
    #expect(store.placeholderID != nil)
    #expect(records.loadProfiles().isEmpty)
    store.largeGrid = true
    let saved = records.loadProfiles()
    #expect(saved.count == 1)
    #expect(store.placeholderID == nil)
    #expect(saved[0].settings.largeGrid == true)
    #expect(saved[0].settings.judgePreset == "shikkari")
    #expect(saved[0].settings.mainCharacter == "ton")
  }

  @Test("行が消えたあとの新しい最初の子は、前の iPad の値ではなく、最初の値")
  func placeholderAfterVanishUsesDefaults() {
    let defaults = makeDefaults()
    defaults.set("kicchiri", forKey: "preset")
    let records = RecordStore(url: nil, defaults: defaults)
    #expect(records.insert(Profile(name: "ゆうと", face: "a")))
    let store = ProgressStore(records: records, defaults: defaults)
    #expect(store.preset == .kicchiri)
    records.deleteProfile(store.currentProfileID)
    store.setPenColor(.red)
    #expect(store.placeholderID == store.currentProfileID)
    #expect(store.preset == .hajimete)
  }

  @Test("使っていない子の行が消えていたら、消えた子の扱いにせず、読み直す")
  func missingOtherChildReloads() {
    let (store, records, first, second) = makeStore()
    records.deleteProfile(second)
    store.setSetting(of: second) { $0.judgePreset = "kicchiri" }
    #expect(store.currentProfileID == first)
    #expect(store.vanishPending == false)
    #expect(store.profiles.profile(second) == nil)
    #expect(store.profiles.profile(first) != nil)
  }
}
