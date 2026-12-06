import CloudKit
import ContentModel
import CryptoKit
import Foundation
import JudgeKit
import Observation
import PracticeKit
import RecordKit

/// 練習の進み具合（D44）。学習記録とまちの物は端末に保存する（RecordStore）。
/// 保護者用の設定は、いまは UserDefaults に置く。
@Observable
final class ProgressStore {
  static let shared = ProgressStore()

  private let records: RecordStore

  /// 子どもたち（D16・D19）。
  private(set) var profiles: ProfileList
  /// いま使っている子。iPad ごとに「いつも使う子」として覚える（D16）。
  private(set) var currentProfileID: UUID
  /// 子どもの切り替えに保護者用の確認を求めるか（§5.3。初期値はオフ）。
  var confirmsProfileSwitch: Bool {
    didSet { defaults.set(confirmsProfileSwitch, forKey: "confirmsProfileSwitch") }
  }

  /// プロフィールの顔（仮の絵）。
  static let faces = [
    "hare.fill", "tortoise.fill", "cat.fill", "dog.fill", "bird.fill", "fish.fill", "ladybug.fill",
    "teddybear.fill",
  ]

  /// いまの子のペンの色（選んでいなければ青。D88）。
  var penColor: PenColor { currentProfile?.penColor ?? .default }
  /// まだペンの色を選んでいない（はじめての起動で1回選ぶ。D88）。
  var needsPenColorChoice: Bool { currentProfile?.penColor == nil }

  func setPenColor(_ color: PenColor) {
    guard var profile = currentProfile else { return }
    profile.penColor = color
    updateProfile(profile)
  }

  var currentProfile: Profile? { profiles.profile(currentProfileID) }

  /// 学習記録（D25）。書き足すのは `record` から。
  private(set) var log: LearningLog
  /// まちに置いた物（D43・D53）。
  private(set) var placed: [PlacedObject]
  /// おもちゃばこの「出した」「しまった」の行（D82・D185）。
  private(set) var moves: [ToyBoxMove] = []
  /// まちと いえに出ている物と、おもちゃばこの中身（行から計算する）。
  var board: ToyBoxBoard { ToyBoxBoard(placed: placed, moves: moves) }
  /// ステッカーの行（手に入れた・貼った・はがした。D190）。
  private(set) var stickerEvents: [StickerEvent] = []
  /// 持っているステッカーと、貼ってある場所（行から計算する）。
  var stickers: [OwnedSticker] { StickerBook.owned(stickerEvents) }
  /// 最後に保存した時刻（保護者用の画面の「学習記録の管理」に出す。D63）。
  private(set) var lastSaved: Date?

  /// ④ に合格した「慣れた字」（D56）。記録から計算する。
  var mastered: Set<String> {
    Set(log.map.filter { $0.value == .wroteAlone }.map(\.key))
  }

  // MARK: - 子どもごとの練習の設定（D227）

  /// 子ども1人の練習の設定（すべて決まった値。`ChildSettings` から3段で決める）。
  struct PracticeSettings: Equatable {
    var preset: JudgePreset
    var showsEndingHints: Bool
    var modelSpeed: ModelSpeed
    var largeGrid: Bool
    var usesPressure: Bool
    var showsSubtitles: Bool
    var mainCharacter: MainCharacter
  }

  /// この iPad の、前の版の全体の設定（D227）。子が決めていない項目は、これを使う。
  /// 前の版は iPad ぜんたいに1つだった。起動のときに読むだけで、もう書かない。
  private let legacySettings: ChildSettings

  private static func readLegacy(_ defaults: UserDefaults) -> ChildSettings {
    ChildSettings(
      judgePreset: defaults.string(forKey: "preset"),
      showsEndingHints: defaults.object(forKey: "showsEndingHints") as? Bool,
      modelSpeed: defaults.string(forKey: "modelSpeed"),
      largeGrid: defaults.object(forKey: "largeGrid") as? Bool,
      usesPressure: defaults.object(forKey: "usesPressure") as? Bool,
      showsSubtitles: defaults.object(forKey: "showsSubtitles") as? Bool,
      mainCharacter: defaults.string(forKey: mainCharacterKey))
  }

  /// その子の設定（保護者用の画面で見ている子にも使う）。子がいなければ最初の値。
  func practiceSettings(of id: UUID?) -> PracticeSettings {
    let resolved = (profiles.profile(id)?.settings ?? ChildSettings())
      .resolved(legacy: legacySettings)
    return PracticeSettings(
      preset: JudgePreset(rawValue: resolved.judgePreset) ?? .hajimete,
      showsEndingHints: resolved.showsEndingHints,
      modelSpeed: ModelSpeed(rawValue: resolved.modelSpeed) ?? .normal,
      largeGrid: resolved.largeGrid, usesPressure: resolved.usesPressure,
      showsSubtitles: resolved.showsSubtitles,
      mainCharacter: MainCharacter(rawValue: resolved.mainCharacter) ?? .ton)
  }

  /// その子の設定を1つ変える。保護者が変えたときだけ書く（読み込みでは書かない。D227）。
  /// 書くのは、変えた項目だけ（古い写しの値で、ほかの iPad の新しい値を上書きしない）。
  /// 最初の子（まだ保存していない）なら、このときに子ごと保存する（アプリを閉じても残る。D194）。
  func setSetting(of id: UUID, _ change: (inout ChildSettings) -> Void) {
    guard var profile = profiles.profile(id) else { return }
    let old = profile.settings
    change(&profile.settings)
    guard profile.settings != old else { return }
    persist(profile, settingsPatch: profile.settings.changes(from: old))
  }

  /// 最初の子を保存するとき、決めていない設定を、前の iPad の値か最初の値で埋める（D227）。
  private func filledForFirstSave(_ profile: Profile) -> Profile {
    var profile = profile
    profile.settings = profile.settings.resolved(legacy: legacySettings).asSettings
    return profile
  }

  private var current: PracticeSettings { practiceSettings(of: currentProfileID) }

  /// 判定のおまかせ設定（D22）。いまの子の分。
  var preset: JudgePreset {
    get { current.preset }
    set { setSetting(of: currentProfileID) { $0.judgePreset = newValue.rawValue } }
  }
  /// とめ・はね・はらいのヒントを出す（D145）。
  var showsEndingHints: Bool {
    get { current.showsEndingHints }
    set { setSetting(of: currentProfileID) { $0.showsEndingHints = newValue } }
  }
  /// 保護者用の確認で iPad のパスコードも求める（D64）。
  var requiresDeviceAuth: Bool {
    didSet { defaults.set(requiresDeviceAuth, forKey: "requiresDeviceAuth") }
  }

  // MARK: - 音と表示（§5.3）

  /// お手本（書き順のアニメーション）の速さ。
  enum ModelSpeed: String, CaseIterable {
    case slow
    case normal
    case fast

    /// 1画にかける時間の倍率。
    var factor: Double {
      switch self {
      case .slow: 1.5
      case .normal: 1
      case .fast: 0.65
      }
    }
  }

  var voiceVolume: Double { didSet { defaults.set(voiceVolume, forKey: "voiceVolume") } }
  var bgmVolume: Double { didSet { defaults.set(bgmVolume, forKey: "bgmVolume") } }
  var effectVolume: Double { didSet { defaults.set(effectVolume, forKey: "effectVolume") } }
  /// おとなしモード（声も含めてすべての音を止める。§3.9）。
  var quietMode: Bool { didSet { defaults.set(quietMode, forKey: "quietMode") } }
  /// 字幕（吹き出し）。最初はオン（§3.9）。子ごと（D227）。
  var showsSubtitles: Bool {
    get { current.showsSubtitles }
    set { setSetting(of: currentProfileID) { $0.showsSubtitles = newValue } }
  }
  var modelSpeed: ModelSpeed {
    get { current.modelSpeed }
    set { setSetting(of: currentProfileID) { $0.modelSpeed = newValue.rawValue } }
  }
  /// マスを大きくする。
  var largeGrid: Bool {
    get { current.largeGrid }
    set { setSetting(of: currentProfileID) { $0.largeGrid = newValue } }
  }
  /// 筆圧を使う（D66。最初はオン）。
  var usesPressure: Bool {
    get { current.usesPressure }
    set { setSetting(of: currentProfileID) { $0.usesPressure = newValue } }
  }

  // MARK: - iCloud の同期（D63）

  /// iCloud で同期する（最初はオン）。切り替えは、つぎに アプリを ひらいたときから効く
  /// （保存先を開き直す必要があるため。安全で単純な方を選んだ）。
  /// オフでも端末と iCloud のデータは残り、オンに戻すと端末の行がそのまま上がる（行の ID で二重にしない）。
  var syncsWithICloud: Bool {
    didSet {
      defaults.set(syncsWithICloud, forKey: Self.syncKey)
      // オフにしたら「前に同期できた」の印も消す（D159）。
      if !syncsWithICloud { RecordStore.setSyncedBefore(false, defaults) }
    }
  }
  nonisolated static let syncKey = "syncsWithICloud"
  /// この起動で同期が動いている。
  var isSyncRunning: Bool { records.syncing }
  /// さいごに iCloud に ほぞんした じかん（D63）。
  private(set) var lastExported: Date?
  /// さいごに iCloud から とりこんだ じかん。
  private(set) var lastImported: Date?
  /// 同期の問題（保護者用の画面にだけ出す。D117）。
  private(set) var syncProblem: RecordStore.SyncProblem?

  /// iCloud のアカウントの状態（保護者用の画面だけに出す）。
  enum AccountState: Equatable {
    case checking
    case available
    case noAccount
    case restricted
    case temporarilyUnavailable
    /// 確かめられない（署名なしのビルドなど）。
    case unknown
  }
  private(set) var accountState: AccountState = .checking
  private var accountObserver: (any NSObjectProtocol)?

  // MARK: - iCloud のアカウントが変わったとき（D194）

  /// iCloud のサインアウトやアカウントの切り替えで、システムは端末の中の同期の行を消すことがある
  /// （避ける方法はない）。次の起動で子どもが0人に見えても、黙って新しく始めない。
  /// 保護者用の画面にだけ、理由を知らせる。
  enum AccountNotice: String, Equatable {
    /// 別の iCloud アカウントになった。
    case changed
    /// iCloud からサインアウトした。
    case signedOut
    /// 前は子どもがいたのに、この iPad の中の記録が見つからない。
    case dataMissing
  }
  private(set) var accountNotice: AccountNotice?
  private(set) var accountNoticeDate: Date?
  nonisolated static let accountNoticeKey = "accountNotice"
  nonisolated static let accountNoticeDateKey = "accountNoticeDate"
  nonisolated static let accountMarkKey = "iCloudAccountMark"
  nonisolated static let accountNoticeShownKey = "accountNoticeShownFor"
  /// 前の起動までに、保存された子がいたか。
  nonisolated static let hadProfilesKey = "hadSavedProfiles"

  func dismissAccountNotice() {
    accountNotice = nil
    accountNoticeDate = nil
    defaults.removeObject(forKey: Self.accountNoticeKey)
    defaults.removeObject(forKey: Self.accountNoticeDateKey)
  }

  private func showAccountNotice(_ notice: AccountNotice) {
    accountNotice = notice
    accountNoticeDate = Date()
    defaults.set(notice.rawValue, forKey: Self.accountNoticeKey)
    defaults.set(accountNoticeDate, forKey: Self.accountNoticeDateKey)
  }

  /// アカウントの印（CloudKit のユーザー ID を一方向に変えたもの）。端末の中だけに置く。
  private func currentAccountMark() async -> String? {
    guard let id = try? await CKContainer(identifier: RecordStore.cloudContainerID).userRecordID()
    else { return nil }
    let digest = SHA256.hash(data: Data(id.recordName.utf8))
    return digest.map { String(format: "%02x", $0) }.joined()
  }

  /// アカウントの状態から、変わったかを確かめて、保護者に知らせる。
  private func evaluateAccountChange() async {
    let previous = defaults.string(forKey: Self.accountMarkKey)
    switch accountState {
    case .available:
      guard let mark = await currentAccountMark() else { return }
      let outcome = ICloudAccountWatch.evaluate(
        previous: previous, current: mark, accountKnown: true)
      defaults.set(mark, forKey: Self.accountMarkKey)
      if outcome == .changed { showAccountNotice(.changed) }
    case .noAccount:
      let outcome = ICloudAccountWatch.evaluate(
        previous: previous, current: nil, accountKnown: true)
      // 同じ「サインアウト」を何度も知らせない。
      let shown = "signedOut:\(previous ?? "")"
      if outcome == .signedOut, defaults.string(forKey: Self.accountNoticeShownKey) != shown {
        defaults.set(shown, forKey: Self.accountNoticeShownKey)
        showAccountNotice(.signedOut)
      }
    default: break
    }
  }

  /// アカウントの状態を確かめる。サインインや切り替えのたびにもう一度確かめる。
  func refreshAccountState() async {
    guard !RecordStore.isLocalOnlyRun, RecordStore.hasCloudEntitlement else {
      accountState = .unknown
      return
    }
    if accountObserver == nil, syncsWithICloud {
      accountObserver = NotificationCenter.default.addObserver(
        forName: .CKAccountChanged, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { Task { await self?.refreshAccountState() } }
      }
    }
    do {
      let status = try await CKContainer(identifier: RecordStore.cloudContainerID).accountStatus()
      switch status {
      case .available: accountState = .available
      case .noAccount: accountState = .noAccount
      case .restricted: accountState = .restricted
      case .temporarilyUnavailable: accountState = .temporarilyUnavailable
      default: accountState = .unknown
      }
    } catch {
      accountState = .unknown
    }
    // 同期をオフにしているときは、アカウントの印を調べない（iCloud に問い合わせない。D194）。
    if syncsWithICloud {
      await evaluateAccountChange()
      // サインアウトやアカウントの切り替えで、子の行が消えていないか確かめる（D197）。
      // システムが行を消すのが少し遅れることがあるので、少し待ってもう一度確かめる。
      checkProfileVanished()
      try? await Task.sleep(for: .seconds(3))
      checkProfileVanished()
    }
  }

  /// アプリを開いたときに、iCloud のアカウントの見張りを始める（D197）。
  /// 同期がオンのときだけ。保護者用の画面を開かなくても、サインアウトに気づけるようにする。
  func startAccountWatch() {
    guard syncsWithICloud, accountObserver == nil else { return }
    Task { await refreshAccountState() }
  }

  private func handle(_ event: RecordStore.SyncEvent) {
    switch event {
    case .exported(let date):
      lastExported = date
      syncProblem = nil
    case .imported(let date):
      lastImported = date
      syncProblem = nil
      firstImportWait.importFinished()
      finishFirstImportWaitIfNeeded()
    case .failed(let problem):
      syncProblem = problem
      firstImportWait.importFailed()
      finishFirstImportWaitIfNeeded()
    case .remoteChange: scheduleReload()
    case .zoneDeleted: handleRemoteZoneDeleted()
    }
  }

  // MARK: - 最初の取り込み待ち（D63）

  /// 2台目の最初の起動で、iCloud からの最初の取り込みを待っている（最大10秒）。
  /// 待っているあいだは、ホームではなく「じゅんびちゅう」の画面を出す。
  private(set) var firstImportWait: FirstImportWait
  /// まだ保存していない最初の子の ID（D194）。子が1人もいない起動では、名前のない子を画面の中だけに
  /// 作っておき、保護者や子どもが何かするまで保存しない。保存してしまうと、2台目で取り込みが
  /// 10秒より遅れたとき、空の子が残って、あとから届いた本物の子と二重になる。
  /// 本物の子が届いたら、この子は捨てて、本物に入れ替える。
  private(set) var placeholderID: UUID?
  var isWaitingForFirstImport: Bool { firstImportWait.isWaiting }
  private var firstImportSettled = false

  /// 保存していない最初の子を、保存する（子や保護者が何かしたとき。D194）。
  private func materializePlaceholder() {
    guard let id = placeholderID else { return }
    guard let profile = profiles.profile(id) else {
      placeholderID = nil
      return
    }
    placeholderID = nil
    // 保存できなかったら、最初の子のまま残す（次の書き込みを「消えた」と見なさない。D197）。
    let filled = filledForFirstSave(profile)
    profiles.update(filled)
    guard records.insert(filled) else {
      placeholderID = id
      return
    }
    defaults.set(true, forKey: Self.hadProfilesKey)
  }

  /// 待ちが終わっていたら、画面の中身を決める。取り込みで届いた子がいれば、その子を使う。
  private func finishFirstImportWaitIfNeeded() {
    guard !firstImportWait.isWaiting, !firstImportSettled else { return }
    firstImportSettled = true
    defaults.set(true, forKey: Self.firstLaunchDoneKey)
    if placeholderID != nil { reloadFromStore() }
  }

  /// 待ちの時間を進める。期限になったら待つのをやめる。
  func tickFirstImportWait(now: Date = Date()) {
    firstImportWait.tick(now: now)
    finishFirstImportWaitIfNeeded()
  }

  /// 待つ残りの時間（画面の待ち時間の計算に使う）。
  func firstImportWaitRemaining(now: Date = Date()) -> TimeInterval {
    firstImportWait.remaining(now: now)
  }

  nonisolated static let firstLaunchDoneKey = "firstLaunchDone"

  // MARK: - はじめての流れ（D23）

  nonisolated static let adultOnboardingDoneKey = "onboardingAdultDone"
  nonisolated static let mainCharacterKey = "mainCharacter"

  /// 前半（おとなの設定）を終えた、または飛ばした。
  private(set) var adultOnboardingDone = false
  /// 後半を「←」で抜けた子（この起動のあいだだけ。次の起動ではまた出る）。
  private var childOnboardingLeft: Set<UUID> = []
  /// 子が選んだ主人公（D8・D39。あとで変えられる）。
  var mainCharacter: MainCharacter {
    get { current.mainCharacter }
    set { setSetting(of: currentProfileID) { $0.mainCharacter = newValue.rawValue } }
  }

  /// いまの子が1字でも1語でも練習したことがある（「記録だけリセット」のあとは、まだ）。
  var currentHasPractice: Bool {
    !log.currentCharacters.isEmpty || !log.currentWords.isEmpty
  }

  /// はじめての流れのどこから始めるか。出さないときは nil（D23・D63）。
  /// 後半を終えたかどうかは、練習の記録があるかで決まる（最初の1字を書けば記録が残る）。
  var onboardingStage: OnboardingStage? {
    guard let profile = currentProfile else { return nil }
    #if DEBUG
      // 確かめ用: `-skipOnboarding YES` で出さない（`-screen`・`-openParent`・`-mapChar` のときも出さない）。
      if defaults.bool(forKey: "skipOnboarding")
        || ["screen", "openParent", "mapChar"].contains(where: {
          defaults.string(forKey: $0) != nil
        })
      {
        return nil
      }
    #endif
    return Onboarding.stage(
      for: Onboarding.Situation(
        adultDone: adultOnboardingDone,
        waitingForFirstImport: isWaitingForFirstImport,
        profileCount: profiles.profiles.count,
        currentHasName: !profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        currentHasPractice: currentHasPractice,
        currentChildDone: childOnboardingLeft.contains(profile.id)))
  }

  func finishAdultOnboarding() {
    adultOnboardingDone = true
    defaults.set(true, forKey: Self.adultOnboardingDoneKey)
  }

  /// 後半を「←」で抜ける。この起動のあいだは、この子には出さない。
  func leaveChildOnboarding() {
    childOnboardingLeft.insert(currentProfileID)
  }

  // MARK: - iCloud のデータを消す（D85）

  enum CloudDeleteState: Equatable {
    case idle
    case deleting
    case done
    case failed
  }
  private(set) var cloudDeleteState: CloudDeleteState = .idle
  /// ほかの iPad が iCloud のデータを消したと知った日時（保護者用の画面にだけ知らせる）。
  private(set) var cloudDeletedNotice: Date?
  nonisolated static let cloudDeletedNoticeKey = "cloudDeletedNotice"

  /// 「iCloud のデータを消す」。先にこの iPad の同期をオフにし、iCloud の置き場所を消す。
  /// この iPad の中のデータは残す。署名なしのビルドなどでは何もしない。
  func deleteICloudData() async {
    guard RecordStore.hasCloudEntitlement, !RecordStore.isLocalOnlyRun,
      accountState == .available, cloudDeleteState != .deleting
    else { return }
    cloudDeleteState = .deleting
    // 先にオフ（次の起動でも上げ直さないよう、保存する）。動いている同期も止める。
    syncsWithICloud = false
    records.stopSync()
    do {
      cloudDeleteState = try await RecordStore.deleteCloudZone() ? .done : .idle
    } catch {
      cloudDeleteState = .failed
    }
  }

  /// ほかの iPad が iCloud のデータを消していた。同期をオフにし、上げ直さず、保護者に知らせる（D159）。
  /// 標準のしくみは、置き場所が消えているのに気づくと作り直して上げ直すことがある。
  /// そのため同期を止めたあと、もう一度置き場所を消して、ほかの iPad の「消す」を勝たせる。
  /// 同期をオフにした保存先は端末の中だけなので、これ以上この出来事は来ず、くり返さない。
  private func handleRemoteZoneDeleted() {
    // 自分で消した直後に届いた出来事や、2度目の出来事は無視する。
    guard syncsWithICloud else { return }
    syncsWithICloud = false
    records.stopSync()
    Task { _ = try? await RecordStore.deleteCloudZone() }
    let now = Date()
    cloudDeletedNotice = now
    defaults.set(now, forKey: Self.cloudDeletedNoticeKey)
  }

  func dismissCloudDeletedNotice() {
    cloudDeletedNotice = nil
    defaults.removeObject(forKey: Self.cloudDeletedNoticeKey)
  }

  // MARK: - 読み直し（D194）

  private var reloadCoalescer = ReloadCoalescer()

  /// 読み直しの依頼をまとめる。短い間にたくさん届いても、読み直しは1回にする。
  private func scheduleReload() {
    guard reloadCoalescer.request() else { return }
    let delay = reloadCoalescer.interval
    Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard let self, self.reloadCoalescer.fire() else { return }
      self.reloadFromStore()
    }
  }

  /// ほかの iPad の変更を画面に反映する。
  func reloadFromStore() {
    // 保存先を開き直している間は、0人に見えても消えたと決めない（D197）。
    guard records.canRead else { return }
    let loaded = records.loadProfiles()
    switch ProfileVanish.reloadAction(
      placeholderID: placeholderID, currentID: currentProfileID, loadedIDs: loaded.map(\.id))
    {
    case .keepPlaceholder:
      // まだ何も届いていない。最初の子のまま待つ（D63・D194）。
      return
    case .vanished:
      // 保存していた子が全員いなくなった。前の子の画面を残さない（D197）。
      profileVanished()
      return
    case .currentGone:
      // いまの子だけ消えた。ほかの iPad が消したのかもしれないので、保護者への知らせは出さない。
      // 書く画面にいるあいだは、出てから切り替える（D197）。
      profileVanished(notifies: false)
      return
    case .adopt:
      // 消えた子がまた読めた。待っていた切り替えはやめる。
      vanishPending = false
    }
    applyLoaded(loaded)
  }

  private func applyLoaded(_ loaded: [Profile]) {
    defaults.set(true, forKey: Self.hadProfilesKey)
    let preferred = defaults.string(forKey: "currentProfile").flatMap(UUID.init(uuidString:))
    let decision = ProfileAdoption.resolve(
      placeholder: placeholderID, current: currentProfileID, loaded: loaded, preferred: preferred)
    profiles = ProfileList(profiles: loaded)
    if decision.dropPlaceholder { placeholderID = nil }
    currentProfileID = decision.currentID
    log = records.loadLog(profile: currentProfileID)
    placed = records.loadPlaced(profile: currentProfileID)
    moves = records.loadMoves(profile: currentProfileID)
    stickerEvents = records.loadStickerEvents(profile: currentProfileID)
  }

  // MARK: - 子の行が消えたとき（D197）

  /// 子の行が消えたと分かって、画面の切り替えを待っている。待つあいだは、保存先に何も書かない。
  private(set) var vanishPending = false
  /// 子どもが書く画面にいる（ContentView が知らせる）。書く画面を出るまで、切り替えを待つ。
  private var isWritingActive = false

  /// 子の行が消えたかを判断してよいか。保存先が読めないとき、メモリの中だけで動いているときは、
  /// 空に見えても消えたとは決めない（D197）。
  private var canJudgeVanish: Bool {
    records.canRead && records.openFallback != .memoryOnly
  }

  func setWritingActive(_ active: Bool) {
    isWritingActive = active
    if !active, vanishPending { switchAwayFromVanished() }
  }

  /// いまの子の行がまだあるか確かめる。消えていれば、消えた子の扱いにする。
  func checkProfileVanished() {
    guard canJudgeVanish, !vanishPending else { return }
    guard
      ProfileVanish.isVanished(
        profileID: currentProfileID, placeholderID: placeholderID,
        rowExists: records.profileExists(currentProfileID))
    else { return }
    profileVanished()
  }

  /// 子の行が消えていた。保護者に知らせ、画面は書く画面を出てから切り替える。
  /// 待つあいだは、保存先に書かない（消えた子の ID で行を作らない）。
  private func profileVanished(notifies: Bool = true) {
    if notifies, accountNotice == nil { showAccountNotice(.dataMissing) }
    switch ProfileVanish.switchTiming(isWriting: isWritingActive) {
    case .now: switchAwayFromVanished()
    case .deferred: vanishPending = true
    }
  }

  /// 消えた子の画面の中身を捨てる。残っている子がいればその子に、いなければ、名前のない新しい子
  /// （新しい ID。前の名前・顔などは写さない。D194 の形）にする。
  private func switchAwayFromVanished() {
    vanishPending = false
    let loaded = records.canRead ? records.loadProfiles() : []
    if !loaded.isEmpty {
      applyLoaded(loaded)
      return
    }
    // 消えたあとの新しい子は、前の iPad の値ではなく、最初の値で始める（D227）。
    let fresh = Profile(
      name: "", face: Self.faces[0], settings: ChildSettings.defaults.asSettings)
    placeholderID = fresh.id
    profiles = ProfileList(profiles: [fresh])
    currentProfileID = fresh.id
    defaults.removeObject(forKey: "currentProfile")
    log = LearningLog()
    placed = []
    moves = []
    stickerEvents = []
    childOnboardingLeft = []
  }

  /// その子の記録を書いてよいか決める。最初の子（まだ保存していない）なら、先に保存する（D194）。
  /// 行が消えていたら、書かずに、消えた子の扱いにする（D197）。
  private func writeGate(for id: UUID) -> ProfileVanish.WriteGate {
    let isPlaceholder = placeholderID == id
    let gate = ProfileVanish.writeGate(
      switchPending: vanishPending, isPlaceholder: isPlaceholder,
      rowExists: isPlaceholder || !canJudgeVanish || records.profileExists(id))
    switch gate {
    case .write:
      materializePlaceholder()
      // 最初の子を保存できなかったら、保存先には書かない。
      if placeholderID == id { return .memoryOnly }
    case .drop:
      guard id == currentProfileID else {
        reloadFromStore()
        return .drop
      }
      profileVanished()
      // 書く画面にいて切り替えを待つなら、画面の中だけ変える。
      return vanishPending ? .memoryOnly : .drop
    case .memoryOnly: break
    }
    return gate
  }

  private let defaults: UserDefaults

  init(records: RecordStore = ProgressStore.makeRecordStore(), defaults: UserDefaults = .standard) {
    self.records = records
    self.defaults = defaults
    syncsWithICloud = defaults.object(forKey: Self.syncKey) as? Bool ?? true
    var list = ProfileList(profiles: records.loadProfiles())
    // 同期が動いていて、最初の起動で、端末に子がいなければ、最初の取り込みを待つ（D63）。
    // 前は子がいたのに0人（行がシステムに消された）ときも、取り込みを待つ（D194）。
    let hadProfilesBefore = defaults.bool(forKey: Self.hadProfilesKey)
    var needsWait =
      records.syncing && list.profiles.isEmpty
      && (!defaults.bool(forKey: Self.firstLaunchDoneKey) || hadProfilesBefore)
    #if DEBUG
      // 確かめ用: `-forceFirstImportWait YES` で、同期なしでも待ちの画面を10秒出す。
      if defaults.bool(forKey: "forceFirstImportWait") { needsWait = true }
    #endif
    firstImportWait = FirstImportWait(needed: needsWait, now: Date())
    if list.profiles.isEmpty {
      // 名前のない子を1人、画面の中だけに作っておく（呼び名はあとで保護者が決める）。
      // 何かするまで保存しない（2台目で、1台目の子と二重にならないように。D194）。
      let first = Profile(name: "", face: Self.faces[0])
      placeholderID = first.id
      list.add(first)
      // 前は子がいたのに0人。サインアウトや別のアカウントで消えたのかもしれない（D194）。
      if records.openFallback != .memoryOnly,
        ICloudAccountWatch.lostLocalData(
          hadProfilesBefore: hadProfilesBefore, loadedProfileCount: 0)
      {
        defaults.set(Date(), forKey: Self.accountNoticeDateKey)
        defaults.set(AccountNotice.dataMissing.rawValue, forKey: Self.accountNoticeKey)
      }
    } else {
      defaults.set(true, forKey: Self.hadProfilesKey)
    }
    if !needsWait { defaults.set(true, forKey: Self.firstLaunchDoneKey) }
    firstImportSettled = !needsWait
    accountNotice = defaults.string(forKey: Self.accountNoticeKey).flatMap(
      AccountNotice.init(rawValue:))
    accountNoticeDate = defaults.object(forKey: Self.accountNoticeDateKey) as? Date
    cloudDeletedNotice = defaults.object(forKey: Self.cloudDeletedNoticeKey) as? Date
    #if DEBUG
      // 確かめ用: `-resetOnboarding YES` で、はじめての流れをもう一度出す。
      if defaults.bool(forKey: "resetOnboarding") {
        defaults.removeObject(forKey: Self.adultOnboardingDoneKey)
      }
    #endif
    adultOnboardingDone = defaults.bool(forKey: Self.adultOnboardingDoneKey)
    legacySettings = Self.readLegacy(defaults)
    #if DEBUG
      // 確かめ用の起動の引数 `-penColor red` で、色を決めておく。
      if let key = defaults.string(forKey: "penColor"), let color = PenColor(rawValue: key),
        var first = list.profiles.first
      {
        first.penColor = color
        list.update(first)
      }
    #endif
    profiles = list
    let preferred = defaults.string(forKey: "currentProfile").flatMap(UUID.init(uuidString:))
    let current = list.current(preferred: preferred)?.id ?? list.profiles[0].id
    currentProfileID = current
    log = records.loadLog(profile: current)
    placed = records.loadPlaced(profile: current)
    moves = records.loadMoves(profile: current)
    stickerEvents = records.loadStickerEvents(profile: current)
    confirmsProfileSwitch = defaults.bool(forKey: "confirmsProfileSwitch")
    voiceVolume = defaults.object(forKey: "voiceVolume") as? Double ?? 1.0
    bgmVolume = defaults.object(forKey: "bgmVolume") as? Double ?? 0.5
    effectVolume = defaults.object(forKey: "effectVolume") as? Double ?? 0.7
    quietMode = defaults.bool(forKey: "quietMode")
    requiresDeviceAuth = defaults.bool(forKey: "requiresDeviceAuth")
    records.onSyncEvent = { [weak self] in self?.handle($0) }
  }

  /// 確かめ用の起動の引数 `-inMemoryStore YES` で、保存しないで動かす。
  static func makeRecordStore() -> RecordStore {
    #if DEBUG
      if UserDefaults.standard.bool(forKey: "inMemoryStore") { return RecordStore(url: nil) }
    #endif
    let sync = UserDefaults.standard.object(forKey: syncKey) as? Bool ?? true
    return RecordStore(cloudSync: sync, defaults: .standard)
  }

  func record(_ record: CharacterRecord) {
    let gate = writeGate(for: currentProfileID)
    guard gate != .drop else { return }
    log.append(record)
    guard gate == .write else { return }
    records.append(log.characters.last ?? record, profile: currentProfileID)
    lastSaved = records.lastSaved
  }

  func record(_ record: WordRecord) {
    let gate = writeGate(for: currentProfileID)
    guard gate != .drop else { return }
    log.append(record)
    guard gate == .write else { return }
    records.append(log.words.last ?? record, profile: currentProfileID)
    lastSaved = records.lastSaved
  }

  func place(_ object: PlacedObject) {
    let gate = writeGate(for: currentProfileID)
    guard gate != .drop else { return }
    placed.append(object)
    guard gate == .write else { return }
    records.append(object, profile: currentProfileID)
    lastSaved = records.lastSaved
  }

  /// おもちゃばこの物を出す（D74・D82）。出してからいちばん長い物と入れ替わる。行を足すだけ。
  func takeOut(_ id: UUID, date: Date = Date()) {
    let rows = board.takeOut(id, moves: moves, date: date)
    guard !rows.isEmpty else { return }
    let gate = writeGate(for: currentProfileID)
    guard gate != .drop else { return }
    for row in rows {
      moves.append(row)
      if gate == .write { records.append(row, profile: currentProfileID) }
    }
    if gate == .write { lastSaved = records.lastSaved }
  }

  /// 出ている物を おもちゃばこにしまう（D233）。置き場所は空のままになり、箱の物は自動では出ない。行を足すだけ。
  func putAway(_ id: UUID, date: Date = Date()) {
    let rows = board.putAway(id, moves: moves, date: date)
    guard !rows.isEmpty else { return }
    let gate = writeGate(for: currentProfileID)
    guard gate != .drop else { return }
    for row in rows {
      moves.append(row)
      if gate == .write { records.append(row, profile: currentProfileID) }
    }
    if gate == .write { lastSaved = records.lastSaved }
  }

  // MARK: - おたのしみ ボックスとステッカー（§3.3・§3.5・D54・D190）

  /// おたのしみ ボックスの、いまの状態。字を 5字書くごとに 1つ、1日に 3つまで（D214）。
  func treatBoxState(now: Date = Date(), calendar: Calendar = .current) -> TreatBoxState {
    StickerBook.boxState(
      letters: StickerBook.finishedLetterDates(log.currentCharacters), events: stickerEvents,
      now: now, calendar: calendar)
  }

  /// おたのしみ ボックスを あける。出たステッカーを返す。あけられないときは nil（何も足さない）。
  @discardableResult
  func openTreatBox(now: Date = Date(), calendar: Calendar = .current) -> OwnedSticker? {
    guard treatBoxState(now: now, calendar: calendar) == .ready,
      let name = TreatBox.nextSticker(
        owned: Set(stickers.map(\.sticker)), day: CalendarDay.today(now: now, calendar: calendar),
        childID: currentProfileID.uuidString)
    else { return nil }
    let event = StickerEvent(date: now, action: .earned, sticker: name)
    append(event)
    return OwnedSticker(id: event.id, sticker: name, date: now)
  }

  /// ステッカーを貼る（場所を変えるときも同じ）。行を足すだけ。
  /// 場所の上限（`StickerBook.limit(for:)`）を超えるときは、いちばん前に貼った1枚が入れ物にもどる（D233）。
  func placeSticker(
    _ id: UUID, on surface: StickerEvent.Surface, x: Double, y: Double, date: Date = Date()
  ) {
    for event in StickerBook.placeEvents(
      id, on: surface, x: x, y: y, events: stickerEvents, date: date)
    {
      append(event)
    }
  }

  /// ステッカーを はがす（入れ物に もどる）。行を足すだけ。
  func removeSticker(_ id: UUID, date: Date = Date()) {
    for event in StickerBook.removeEvents(id, events: stickerEvents, date: date) { append(event) }
  }

  /// iPad の時計がずれていても、いちばん新しい行になるようにする。
  private func laterThanStickerRows(_ date: Date) -> Date {
    guard let latest = stickerEvents.map(\.date).max() else { return date }
    return max(date, latest.addingTimeInterval(0.001))
  }

  private func append(_ event: StickerEvent) {
    let gate = writeGate(for: currentProfileID)
    guard gate != .drop else { return }
    stickerEvents.append(event)
    guard gate == .write else { return }
    records.append(event, profile: currentProfileID)
    lastSaved = records.lastSaved
  }

  #if DEBUG
    /// 確かめ用: ステッカーを `count` 枚、おととい手に入れたことにする（`-seedStickers N`）。
    /// `placed` なら、はじめの何枚かを まちと ずかんの表紙に貼っておく。
    func debugSeedStickers(count: Int, placed: Bool = false) {
      guard stickerEvents.isEmpty else { return }
      let start = Date().addingTimeInterval(-86_400 * 2)
      let town: [(Double, Double)] = [(0.25, 0.86), (0.62, 0.70), (1.05, 0.88), (0.42, 0.50)]
      let cover: [(Double, Double)] = [(0.11, 0.27), (0.87, 0.24), (0.12, 0.74)]
      // 24枚をこえる数は、同じ絵をくり返す（上限の確かめ用。`-seedStickers 300`）。
      let names = TreatBox.stickers
      for index in 0..<max(count, 0) {
        let name = names[index % names.count]
        let earned = StickerEvent(
          date: start.addingTimeInterval(Double(index)), action: .earned, sticker: name)
        append(earned)
        guard placed else { continue }
        if index >= town.count + cover.count {
          // 300枚なら、まちは上限（48枚）まで貼り、あとは入れ物に残る。
          placeSticker(
            earned.id, on: .town, x: Double(index % 12) * 0.12, y: 0.3 + Double(index % 5) * 0.12)
        } else if index < town.count {
          placeSticker(earned.id, on: .town, x: town[index].0, y: town[index].1)
        } else if index < town.count + cover.count {
          let spot = cover[index - town.count]
          placeSticker(earned.id, on: .zukan, x: spot.0, y: spot.1)
        }
      }
    }
  #endif

  /// 「記録だけリセット」（D19・§6.3）。その子の記録だけ。まちの物と設定は残す。
  func resetRecords(of id: UUID? = nil) {
    let id = id ?? currentProfileID
    // 最初の子は、どの子の操作でも先に保存する（D194）。
    materializePlaceholder()
    let gate = writeGate(for: id)
    guard gate != .drop else { return }
    if id == currentProfileID { log.reset() }
    guard gate == .write else { return }
    records.appendReset(profile: id)
    lastSaved = records.lastSaved
  }

  /// 全員の記録のリセット（§5.3）。
  func resetAllRecords() {
    for profile in profiles.profiles { resetRecords(of: profile.id) }
  }

  // MARK: - 子どもたち

  /// その子の学習記録。使っている子は、いまの記録そのもの。ほかの子は保存先から読む
  /// （保護者用の画面で、ほかの子を見るとき。使っている子は変えない。D227）。
  func log(for id: UUID) -> LearningLog {
    id == currentProfileID ? log : records.loadLog(profile: id)
  }

  /// 使う子を切り替え、その子の記録とまちを読む。
  func switchProfile(to id: UUID) {
    guard profiles.profile(id) != nil else { return }
    currentProfileID = id
    defaults.set(id.uuidString, forKey: "currentProfile")
    log = records.loadLog(profile: id)
    placed = records.loadPlaced(profile: id)
    moves = records.loadMoves(profile: id)
    stickerEvents = records.loadStickerEvents(profile: id)
  }

  @discardableResult
  func addProfile(_ profile: Profile) -> Bool {
    // 新しい子は、最初の値を全部持って始める。この iPad の前の値は、前からいる子のものだけ（D227）。
    var profile = profile
    if profile.settings.isEmpty { profile.settings = ChildSettings.defaults.asSettings }
    guard profiles.add(profile) else { return false }
    materializePlaceholder()
    records.insert(profile)
    lastSaved = records.lastSaved
    return true
  }

  /// はじめての流れで決めた呼び名などを保存する（D194）。流れの途中で本物の子に入れ替わっていたら、
  /// その子がまだ名前のないときだけ、決めた内容を入れる。名前があれば、本物を守って保存しない。
  func applyOnboardingProfile(_ edited: Profile) {
    if profiles.profile(edited.id) != nil {
      updateProfile(edited)
      return
    }
    guard var current = currentProfile,
      current.name.trimmingCharacters(in: .whitespaces).isEmpty
    else { return }
    current.name = edited.name
    current.honorific = edited.honorific
    current.face = edited.face
    current.handedness = edited.handedness
    updateProfile(current)
  }

  /// 子の名前・顔・ペンの色などを直す。練習の設定（D227）は、ここでは変えない
  /// （古い写しで上書きしないよう、いまの設定を残す）。設定は `setSetting` で変える。
  func updateProfile(_ profile: Profile) {
    // 捨てた最初の子（本物に入れ替わったあと）を、保存し直さない（D194）。
    guard let existing = profiles.profile(profile.id) else { return }
    var profile = profile
    profile.settings = existing.settings
    persist(profile)
  }

  /// 子の行を直す（または最初の子を保存する）。
  /// `settingsPatch` があるときは、設定の列だけ、その項目を書く（名前などは書かない）。なければ、設定の列には触らない。
  private func persist(_ profile: Profile, settingsPatch: ChildSettings? = nil) {
    // 消えた子の切り替えを待つあいだは、画面の中だけ直す（D197）。
    guard !vanishPending else {
      profiles.update(profile)
      return
    }
    if placeholderID == profile.id {
      // 最初の子を、はっきり作る（D194）。
      let profile = filledForFirstSave(profile)
      profiles.update(profile)
      placeholderID = nil
      if records.insert(profile) {
        defaults.set(true, forKey: Self.hadProfilesKey)
      } else {
        placeholderID = profile.id
      }
    } else {
      // 直すだけ。行が消えていたら足さない（前の子の名前を、次の iCloud に上げない。D197）。
      let outcome =
        settingsPatch.map { records.updateSettings(profile: profile.id, patch: $0) }
        ?? records.update(profile)
      switch outcome {
      case .updated, .inserted:
        break
      case .unreadable:
        // 読めないだけ。消えたとは決めず、画面の中だけ直す。
        profiles.update(profile)
        return
      case .missing:
        if canJudgeVanish {
          // 使っている子の行が消えたときだけ、消えた子の扱いにする。ほかの子は、読み直す。
          guard profile.id == currentProfileID else {
            reloadFromStore()
            return
          }
          profileVanished()
          // 切り替えを待つなら、画面の中だけ直す（ペンの色を選べるように）。
          if vanishPending { profiles.update(profile) }
        } else {
          profiles.update(profile)
        }
        return
      }
      profiles.update(profile)
      defaults.set(true, forKey: Self.hadProfilesKey)
    }
    lastSaved = records.lastSaved
  }

  /// プロフィールと、その子の記録を消す（最後の1人は消さない）。
  func deleteProfile(_ id: UUID) {
    guard profiles.remove(id) else { return }
    records.deleteProfile(id)
    if id == currentProfileID, let first = profiles.profiles.first { switchProfile(to: first.id) }
    lastSaved = records.lastSaved
  }

  /// 保存している行の数。
  var savedRowCount: Int { records.rowCount() }

  /// 保存先が開けなかったときの代わりの動き（保護者用の画面にだけ出す。D194）。
  var openFallback: RecordStore.OpenFallback? { records.openFallback }

  /// 記録の書いた線。一覧には入れていないので、要るときに読む（アルバムと再生。D194）。
  func strokes(of record: CharacterRecord) -> [[[Double]]]? {
    record.strokes ?? records.loadStrokes(recordID: record.id)
  }

  /// はじめての流れで、iCloud のオン・オフをすぐ効かせる（D194）。
  /// 何かを保存する前に、保護者の選んだとおりにするため。ふだんの切り替えは次の起動から。
  func applySyncChoiceNow() {
    if syncsWithICloud {
      records.beginSyncNow()
    } else {
      records.stopSync()
    }
  }
}

/// まちに置いた物（試作）。
struct PlacedObject: Identifiable, Hashable {
  var id = UUID()
  /// 手に入れた時間（おもちゃばこの計算に使う。D82）。
  var date = Date()
  var word: String
  var symbol: String
  /// ことばの種類（置き方と動きを決める。D53）。
  var kind: WordKind = .vehicle
  /// 絵・動き・置き場所を決めるもとのことば。えいごの ことば（cat）は、借りた日本語のことば（ねこ）。
  /// 数えるときの `word` は、そのまま英語（D93・D199）。
  var baseWord: String { EnglishWords.base(of: word) }
}
