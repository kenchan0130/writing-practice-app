import CloudKit
import ContentModel
import CoreData
import Foundation
import RecordKit
import UIKit

/// 学習記録とまちの物を、端末に保存する（D44・D63）。
///
/// - 記録は追加するだけの行。リセットは「リセットの印」の行を足す（行は消さない）。
/// - あとで iCloud の同期（`NSPersistentCloudKitContainer`）に切り替えられる形にしておく:
///   どの項目も既定値を持ち、一意の制約を使わない。行ごとの ID で二重を防ぐ（D63）。
/// - 「データの版」を持ち、データの形は項目の追加だけにする（D63）。
final class RecordStore {
  nonisolated static let dataVersion: Int64 = 1

  let container: NSPersistentContainer
  private var context: NSManagedObjectContext { container.viewContext }

  /// iCloud のコンテナ（D44）。自分の非公開データベースだけ使う（家族の共有は作らない。D148）。
  nonisolated static let cloudContainerID = "iCloud.io.github.kenchan0130.mojimachi"

  /// 同期の出来事を知らせる（保護者用の画面に出す。D63）。
  enum SyncEvent: Equatable {
    case exported(Date)
    case imported(Date)
    case failed(SyncProblem)
    /// 別の iPad の変更が入った。画面の読み直しが要る。
    case remoteChange
    /// iCloud のデータの置き場所が消えていた（ほかの iPad が「iCloud のデータを消す」を使った。D85）。
    case zoneDeleted
  }

  /// 同期の問題の種類（保護者用の画面の文言を決める）。
  enum SyncProblem: Equatable {
    case notSignedIn
    case quotaExceeded
    case other
  }

  /// 確かめ用の起動か（テスト、または `-localOnlyStore YES`）。この起動では iCloud に触れない。
  nonisolated static var isLocalOnlyRun: Bool {
    if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return true }
    #if DEBUG
      return UserDefaults.standard.bool(forKey: "localOnlyStore")
    #else
      return false
    #endif
  }

  /// 署名ありのビルドか（Info.plist の `MojimachiCloudKitEnabled` は、ビルド時に
  /// `CODE_SIGNING_ALLOWED` が入る）。署名なしだと iCloud の権利がなく、`CKContainer` や
  /// Core Data の iCloud の準備で落ちるため、使う前にここで確かめる。
  nonisolated static var hasCloudEntitlement: Bool {
    (Bundle.main.object(forInfoDictionaryKey: "MojimachiCloudKitEnabled") as? String) == "YES"
  }

  /// 同期の出来事を受け取る。
  var onSyncEvent: ((SyncEvent) -> Void)?
  /// iCloud の同期が実際に動いているか。
  private(set) var syncing: Bool
  private var observers: [any NSObjectProtocol] = []

  /// この iPad が、これまでに iCloud と同期できたことがあるか（D159）。
  /// 同期をオフにしたとき、「iCloud のデータを消す」のとき、置き場所が消えていたときに消す。
  nonisolated static let syncedBeforeKey = "hasSyncedWithICloud"
  private let defaults: UserDefaults
  /// 保存するファイルがあるか（なければメモリの中だけ）。
  private let hasFile: Bool
  /// 保存するファイルの場所（なければ nil）。
  private let fileURL: URL?
  /// 起動のとき、iCloud の置き場所があるかの確認を待っている（D159）。
  private var pendingZoneCheck = false

  /// 起動のときに、iCloud の置き場所の確認が要るか（D159）。
  /// 同期がオンで、前に同期できたことがあるときだけ要る。はじめての起動は、確認せずに同期する
  /// （置き場所がまだ無いのが普通なので）。
  nonisolated static func needsZoneCheckAtLaunch(syncOn: Bool, syncedBefore: Bool) -> Bool {
    syncOn && syncedBefore
  }

  nonisolated static func hasSyncedBefore(_ defaults: UserDefaults = .standard) -> Bool {
    defaults.bool(forKey: syncedBeforeKey)
  }

  nonisolated static func setSyncedBefore(_ value: Bool, _ defaults: UserDefaults = .standard) {
    if value {
      defaults.set(true, forKey: syncedBeforeKey)
    } else {
      defaults.removeObject(forKey: syncedBeforeKey)
    }
  }

  /// - Parameters:
  ///   - url: 保存するファイル。nil ならメモリの中だけ（確かめ用。iCloud は使わない）。
  ///   - cloudSync: iCloud と同期するか。サインインしていないときは、標準のしくみが
  ///     同期せずに待つ（保存先は開く）。確かめ用の起動（`isLocalOnlyRun`）では同期しない。
  ///
  /// 前に同期できたことがある iPad は、iCloud の置き場所が消されていないかを CloudKit で
  /// 確かめてから同期を始める（D159）。標準のしくみは、置き場所が消えていても作り直して
  /// 上げ直してしまうため、保存先を開く時点では iCloud につなげない。確認の間は端末の中だけで
  /// 開く（起動を止めない）。置き場所があった、または確かめられなかったときは、同期を始める
  /// （いまの動きのまま）。消えていたときは、同期をオフにして保護者に知らせる。
  init(
    url: URL? = RecordStore.defaultURL, cloudSync: Bool = false,
    defaults: UserDefaults = .standard
  ) {
    self.defaults = defaults
    hasFile = url != nil
    fileURL = url
    container = NSPersistentCloudKitContainer(name: "Mojimachi", managedObjectModel: Self.model)
    let description = NSPersistentStoreDescription(url: url ?? URL(fileURLWithPath: "/dev/null"))
    let wantsSync = cloudSync && url != nil && !Self.isLocalOnlyRun && Self.hasCloudEntitlement
    if !cloudSync { Self.setSyncedBefore(false, defaults) }
    let needsCheck = Self.needsZoneCheckAtLaunch(
      syncOn: wantsSync, syncedBefore: Self.hasSyncedBefore(defaults))
    syncing = wantsSync && !needsCheck
    description.cloudKitContainerOptions =
      syncing
      ? NSPersistentCloudKitContainerOptions(containerIdentifier: Self.cloudContainerID) : nil
    description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
    description.setOption(
      true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
    container.persistentStoreDescriptions = [description]
    openWithFallback(description, url: url)
    context.automaticallyMergesChangesFromParent = true
    context.mergePolicy = NSMergePolicy(merge: .mergeByPropertyObjectTrumpMergePolicyType)
    // 自分の保存に印を付ける。iCloud から届いた変更と見分けて、自分の保存では読み直さない（D194）。
    context.transactionAuthor = HistoryAuthor.app
    if syncing {
      observeSync()
    } else if needsCheck, openFallback == nil {
      pendingZoneCheck = true
      Task { await verifyZoneThenStartSync() }
    }
  }

  /// 置き場所があるか確かめてから、同期を始める（D159）。
  private func verifyZoneThenStartSync() async {
    let check = await Self.checkZone()
    // 確認の間に、同期をオフにされていたら始めない。
    guard pendingZoneCheck else { return }
    pendingZoneCheck = false
    switch check {
    case .deleted: onSyncEvent?(.zoneDeleted)
    case .exists, .unknown: startSync()
    }
  }

  /// いますぐ iCloud につなげる（はじめての流れで、保護者が「オン」を選んだとき。D194）。
  /// 署名なしのビルドや確かめ用の起動では何もしない。
  func beginSyncNow() {
    guard hasFile, openFallback != .memoryOnly, !Self.isLocalOnlyRun, Self.hasCloudEntitlement
    else { return }
    startSync()
  }

  /// 端末の中だけで開いている保存先を、iCloud につなげて開き直す。`stopSync` の逆。
  private func startSync() {
    guard !syncing, openFallback != .memoryOnly else { return }
    syncing = true
    save()
    let coordinator = container.persistentStoreCoordinator
    for store in coordinator.persistentStores { try? coordinator.remove(store) }
    for description in container.persistentStoreDescriptions {
      description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(
        containerIdentifier: Self.cloudContainerID)
    }
    if let description = container.persistentStoreDescriptions.first,
      openStores() != nil
    {
      // iCloud につなげて開けなかった。端末の中だけで開き直して、記録を残す（D194）。
      syncing = false
      description.cloudKitContainerOptions = nil
      openFallback = .localOnly
      if openStores() != nil {
        // 端末の中だけでも開けなかった。保存先が無いままにせず、メモリの中だけで動かす。
        description.type = NSInMemoryStoreType
        description.url = nil
        openFallback = .memoryOnly
        if let error = openStores() { Self.lastError = error }
        watchForRetry()
      }
      return
    }
    observeSync()
  }

  /// 保存先が開けなかったときの代わりの動き（D194）。保護者用の画面にだけ知らせる。
  enum OpenFallback: Equatable {
    /// iCloud につなげて開けなかったので、端末の中だけで保存している。
    case localOnly
    /// 端末の中のファイルも開けなかったので、アプリを閉じると記録が消える。
    case memoryOnly
  }
  private(set) var openFallback: OpenFallback?

  private nonisolated final class ErrorBox: @unchecked Sendable {
    var error: Error?
  }

  /// 保存先を開く（同期で終わる）。開けなければそのエラーを返す。
  private func openStores() -> Error? {
    let box = ErrorBox()
    container.loadPersistentStores { _, error in
      if let error { box.error = error }
    }
    return box.error
  }

  /// 保存先を開く。iCloud つきで開けなければ端末の中だけで開き、それも開けなければ
  /// メモリの中だけで開く。記録が毎回消える状態にしない（D194）。
  private func openWithFallback(_ description: NSPersistentStoreDescription, url: URL?) {
    guard openStores() != nil else { return }
    if description.cloudKitContainerOptions != nil {
      description.cloudKitContainerOptions = nil
      syncing = false
      openFallback = .localOnly
      if openStores() == nil { return }
    }
    guard url != nil else { return }
    description.type = NSInMemoryStoreType
    description.url = nil
    openFallback = .memoryOnly
    if let error = openStores() { Self.lastError = error }
    watchForRetry()
  }

  private var retryObserver: (any NSObjectProtocol)?

  /// メモリの中だけで動いているあいだ、アプリに戻るたびに、保存先をもう一度開いてみる（D194）。
  private func watchForRetry() {
    guard retryObserver == nil else { return }
    retryObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.retryFileStore() }
    }
  }

  /// メモリの中の記録をファイルに移して、ふつうの保存先に戻す。移せなければ、そのまま続ける。
  func retryFileStore() {
    guard openFallback == .memoryOnly, let url = fileURL else { return }
    save()
    let coordinator = container.persistentStoreCoordinator
    guard let store = coordinator.persistentStores.first else { return }
    let options: [AnyHashable: Any] = [
      NSPersistentHistoryTrackingKey: true,
      NSPersistentStoreRemoteChangeNotificationPostOptionKey: true,
    ]
    do {
      try coordinator.migratePersistentStore(store, to: url, options: options, type: .sqlite)
    } catch {
      return
    }
    for description in container.persistentStoreDescriptions {
      description.type = NSSQLiteStoreType
      description.url = url
    }
    openFallback = nil
    if let retryObserver { NotificationCenter.default.removeObserver(retryObserver) }
    retryObserver = nil
  }

  /// 同期の出来事を見張る（D63）。
  private func observeSync() {
    // ここから先の変更だけを見る。起動の前の変更は、最初の読み込みで入っている。
    historyToken = container.persistentStoreCoordinator.currentPersistentHistoryToken(
      fromStores: nil)
    purgeOldHistory()
    let center = NotificationCenter.default
    observers.append(
      center.addObserver(
        forName: NSPersistentCloudKitContainer.eventChangedNotification, object: container,
        queue: .main
      ) { [weak self] note in
        let event =
          note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
          as? NSPersistentCloudKitContainer.Event
        let result = event.flatMap(Self.syncResult)
        MainActor.assumeIsolated {
          guard let result else { return }
          switch result {
          case .exported, .imported: self?.markSynced()
          default: break
          }
          self?.onSyncEvent?(result)
        }
      })
    observers.append(
      center.addObserver(
        forName: .NSPersistentStoreRemoteChange, object: container.persistentStoreCoordinator,
        queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated {
          // 自分の保存でも通知が来る。iCloud から届いた変更があるときだけ、画面に知らせる（D194）。
          guard let self, self.hasRemoteChanges() else { return }
          self.onSyncEvent?(.remoteChange)
        }
      })
  }

  /// 7日より古い変更の履歴を捨てる（履歴が増え続けないように。同期は新しい履歴だけ使う）。
  /// 画面を止めないよう、別のコンテキストで行う。
  private func purgeOldHistory() {
    let cutoff = Date().addingTimeInterval(-7 * 86_400)
    container.performBackgroundTask { context in
      _ = try? context.execute(NSPersistentHistoryChangeRequest.deleteHistory(before: cutoff))
    }
  }

  /// 最後に見た変更の印。
  private var historyToken: NSPersistentHistoryToken?

  /// 前に見たあとの変更のうち、iCloud から届いたものがあるか。調べられないときは true（読み直す）。
  private func hasRemoteChanges() -> Bool {
    let request = NSPersistentHistoryChangeRequest.fetchHistory(after: historyToken)
    request.resultType = .transactionsOnly
    guard let result = try? context.execute(request) as? NSPersistentHistoryResult,
      let transactions = result.result as? [NSPersistentHistoryTransaction]
    else { return true }
    if let last = transactions.last { historyToken = last.token }
    #if DEBUG
      // 確かめ用: 見えた作った人の名前。署名ありの実機で、iCloud 由来の名前を人が確かめる（D194）。
      NSLog(
        "[history] authors: %@", transactions.map { $0.author ?? "nil" }.joined(separator: ", "))
    #endif
    return HistoryAuthor.hasRemote(authors: transactions.map(\.author))
  }

  /// この起動の同期を止める。保存先は開き直し、iCloud とのつながりだけ外す（行は消さない。D85）。
  /// 「iCloud のデータを消す」のあと、動いている同期が置き場所を作り直して上げ直さないようにする。
  func stopSync() {
    pendingZoneCheck = false
    Self.setSyncedBefore(false, defaults)
    guard syncing, openFallback != .memoryOnly else { return }
    syncing = false
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    observers = []
    save()
    let coordinator = container.persistentStoreCoordinator
    for store in coordinator.persistentStores { try? coordinator.remove(store) }
    for description in container.persistentStoreDescriptions {
      description.cloudKitContainerOptions = nil
    }
    if let error = openStores() { Self.lastError = error }
  }

  private func markSynced() {
    Self.setSyncedBefore(true, defaults)
  }

  /// NSPersistentCloudKitContainer が使う、非公開データベースの置き場所の名前。
  nonisolated static let cloudZoneName = "com.apple.coredata.cloudkit.zone"

  /// iCloud の置き場所（ゾーン）をまるごと消す（D85）。端末の中のデータは消さない。
  /// 署名なしのビルドや確かめ用の起動では、CloudKit に触れず何もしない（false を返す）。
  /// 同じ Apple アカウントのどの iPad からでも消せる（共有は作らない。D148）。
  nonisolated static func deleteCloudZone() async throws -> Bool {
    guard hasCloudEntitlement, !isLocalOnlyRun else { return false }
    let database = CKContainer(identifier: cloudContainerID).privateCloudDatabase
    let zoneID = CKRecordZone.ID(
      zoneName: cloudZoneName, ownerName: CKCurrentUserDefaultName)
    let result = try await database.modifyRecordZones(saving: [], deleting: [zoneID])
    for deletion in result.deleteResults.values {
      if case .failure(let error) = deletion {
        // もともと無ければ、消えたのと同じ。
        if (error as? CKError)?.code == .zoneNotFound { continue }
        throw error
      }
    }
    return true
  }

  /// 置き場所の確認の結果（D159）。
  enum ZoneCheck: Equatable {
    case exists
    case deleted
    /// 確かめられなかった（オフラインなど）。いまの動きのまま同期を始める。
    case unknown
  }

  /// iCloud の置き場所があるか、CloudKit で確かめる。署名なしのビルドや確かめ用の起動では、
  /// CloudKit に触れず `.unknown` を返す。
  nonisolated static func checkZone() async -> ZoneCheck {
    guard hasCloudEntitlement, !isLocalOnlyRun else { return .unknown }
    let database = CKContainer(identifier: cloudContainerID).privateCloudDatabase
    let zoneID = CKRecordZone.ID(zoneName: cloudZoneName, ownerName: CKCurrentUserDefaultName)
    do {
      _ = try await database.recordZone(for: zoneID)
      return .exists
    } catch {
      return isZoneDeletedError(error) ? .deleted : .unknown
    }
  }

  /// 置き場所が無い（消された）ことを表すエラーか。一番上のエラーだけでなく、
  /// 部分的な失敗（`partialErrorsByItemID`）の中や、元のエラー（underlying）の中も見る。
  /// 取り込みは `partialFailure` に包まれて「Zone Not Found」が入って届くため（D159）。
  nonisolated static func isZoneDeletedError(_ error: Error, depth: Int = 0) -> Bool {
    guard depth < 5 else { return false }
    let nsError = error as NSError
    if nsError.domain == CKErrorDomain {
      let code = CKError.Code(rawValue: nsError.code)
      if code == .zoneNotFound || code == .userDeletedZone { return true }
      if let partial = nsError.userInfo[CKPartialErrorsByItemIDKey] as? [AnyHashable: Error],
        partial.values.contains(where: { isZoneDeletedError($0, depth: depth + 1) })
      {
        return true
      }
    }
    if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error,
      isZoneDeletedError(underlying, depth: depth + 1)
    {
      return true
    }
    if let list = nsError.userInfo["NSUnderlyingErrors"] as? [Error],
      list.contains(where: { isZoneDeletedError($0, depth: depth + 1) })
    {
      return true
    }
    return false
  }

  /// 同期のエラーを、保護者用の画面向けの出来事にする。
  nonisolated static func syncEvent(forError error: Error) -> SyncEvent {
    if isZoneDeletedError(error) { return .zoneDeleted }
    switch (error as? CKError)?.code {
    case .notAuthenticated?, .accountTemporarilyUnavailable?: return .failed(.notSignedIn)
    case .quotaExceeded?: return .failed(.quotaExceeded)
    default: return .failed(.other)
    }
  }

  /// 終わった出来事だけを、保護者用の画面向けの形にする。
  private nonisolated static func syncResult(_ event: NSPersistentCloudKitContainer.Event)
    -> SyncEvent?
  {
    guard let end = event.endDate else { return nil }
    if let error = event.error { return syncEvent(forError: error) }
    switch event.type {
    case .export: return .exported(end)
    case .import: return .imported(end)
    default: return nil
    }
  }

  /// 保存に失敗したときの最後のエラー（子どもには見せず、保護者用の画面にだけ出す。D117）。
  nonisolated(unsafe) static var lastError: Error?

  static var defaultURL: URL {
    let folder = URL.applicationSupportDirectory
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder.appendingPathComponent("Mojimachi.sqlite")
  }

  /// 最後に保存した時刻。
  private(set) var lastSaved: Date?

  // MARK: - 読む

  /// 子ども1人ぶんの学習記録（D16）。
  func loadLog(profile: UUID) -> LearningLog {
    let resets = fetch("ResetMarker", profile: profile).count
    // 線のデータ（strokes）は重いので、一覧では読まない。要るときに `loadStrokes` で読む（D194）。
    let withStrokes = idsWithStrokes(profile: profile)
    let characters = fetchValues("CharacterRecordRow", profile: profile, excluding: ["strokes"])
      .compactMap { values in Self.characterRecord { values[$0] } }
      .map { record -> CharacterRecord in
        var record = record
        record.hasStrokes = withStrokes.contains(record.id)
        return record
      }
    let words = fetch("WordRecordRow", profile: profile).compactMap { row -> WordRecord? in
      guard let id = row.value(forKey: "id") as? UUID, let date = row.value(forKey: "date") as? Date
      else { return nil }
      return WordRecord(
        id: id, date: date, word: row.value(forKey: "word") as? String ?? "",
        generation: Int(row.value(forKey: "generation") as? Int64 ?? 0))
    }
    return LearningLog(
      characters: dedupe(characters), words: dedupe(words), generation: resets)
  }

  /// 線のデータがある行の ID（中身は読まない）。
  private func idsWithStrokes(profile: UUID) -> Set<UUID> {
    let request = NSFetchRequest<NSDictionary>(entityName: "CharacterRecordRow")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["id"]
    request.predicate = NSPredicate(
      format: "profileID == %@ AND strokes != nil", profile as CVarArg)
    let rows = (try? context.fetch(request)) ?? []
    return Set(rows.compactMap { ($0 as? [String: Any])?["id"] as? UUID })
  }

  /// 1つの記録の書いた線（再生とアルバムの絵に使う。必要なときだけ読む。D194）。
  func loadStrokes(recordID: UUID) -> [[[Double]]]? {
    let request = NSFetchRequest<NSManagedObject>(entityName: "CharacterRecordRow")
    request.predicate = NSPredicate(format: "id == %@", recordID as CVarArg)
    request.fetchLimit = 1
    guard let row = (try? context.fetch(request))?.first,
      let data = row.value(forKey: "strokes") as? Data
    else { return nil }
    return try? JSONDecoder().decode([[[Double]]].self, from: data)
  }

  func loadPlaced(profile: UUID) -> [PlacedObject] {
    fetch("PlacedObjectRow", profile: profile)
      .sorted {
        ($0.value(forKey: "date") as? Date ?? .distantPast)
          < ($1.value(forKey: "date") as? Date ?? .distantPast)
      }
      .compactMap { row in
        guard let id = row.value(forKey: "id") as? UUID else { return nil }
        return PlacedObject(
          id: id, date: row.value(forKey: "date") as? Date ?? .distantPast,
          word: row.value(forKey: "word") as? String ?? "",
          symbol: row.value(forKey: "symbol") as? String ?? "",
          // 古い行には種類がない。乗り物として読む。
          kind: (row.value(forKey: "kind") as? String).flatMap(WordKind.init(rawValue:))
            ?? .vehicle)
      }
  }

  /// おもちゃばこの「出した」「しまった」の行（D82・D185）。
  func loadMoves(profile: UUID) -> [ToyBoxMove] {
    dedupe(
      fetch("ToyBoxMoveRow", profile: profile).compactMap { row in
        guard let id = row.value(forKey: "id") as? UUID,
          let date = row.value(forKey: "date") as? Date,
          let object = row.value(forKey: "objectID") as? UUID,
          let action = (row.value(forKey: "action") as? String).flatMap(
            ToyBoxMove.Action.init(rawValue:))
        else { return nil }
        return ToyBoxMove(id: id, date: date, objectID: object, action: action)
      })
  }

  /// ステッカーの行（手に入れた・貼った・はがした。D190）。まとめるのは `StickerBook.owned`。
  func loadStickerEvents(profile: UUID) -> [StickerEvent] {
    dedupe(
      fetch("StickerRow", profile: profile).compactMap { row in
        guard let id = row.value(forKey: "id") as? UUID,
          let date = row.value(forKey: "date") as? Date,
          let action = (row.value(forKey: "action") as? String).flatMap(
            StickerEvent.Action.init(rawValue:))
        else { return nil }
        return StickerEvent(
          id: id, date: date, action: action, itemID: row.value(forKey: "itemID") as? UUID,
          sticker: row.value(forKey: "sticker") as? String ?? "",
          surface: (row.value(forKey: "surface") as? String).flatMap(
            StickerEvent.Surface.init(rawValue:)),
          x: row.value(forKey: "x") as? Double ?? 0, y: row.value(forKey: "y") as? Double ?? 0)
      })
  }

  /// 保存している行の数（保護者用の画面の「学習記録の管理」に出す）。
  func rowCount() -> Int {
    [
      "CharacterRecordRow", "WordRecordRow", "PlacedObjectRow", "ResetMarker", "ProfileRow",
      "ToyBoxMoveRow", "StickerRow",
    ].reduce(
      0
    ) {
      $0 + ((try? context.count(for: NSFetchRequest<NSManagedObject>(entityName: $1))) ?? 0)
    }
  }

  // MARK: - 書く

  func append(_ record: CharacterRecord, profile: UUID) {
    let row = NSEntityDescription.insertNewObject(
      forEntityName: "CharacterRecordRow", into: context)
    row.setValue(profile, forKey: "profileID")
    row.setValue(record.id, forKey: "id")
    row.setValue(record.date, forKey: "date")
    row.setValue(record.characterID, forKey: "characterID")
    row.setValue(record.stage.rawValue, forKey: "stage")
    row.setValue(record.passed, forKey: "passed")
    row.setValue(record.rescued, forKey: "rescued")
    row.setValue(record.reasons.map(\.rawValue).joined(separator: ","), forKey: "reasons")
    row.setValue(record.word, forKey: "word")
    row.setValue(
      record.strokes.flatMap { try? JSONEncoder().encode($0) }, forKey: "strokes")
    row.setValue(Int64(record.generation), forKey: "generation")
    row.setValue(Self.dataVersion, forKey: "dataVersion")
    save()
  }

  func append(_ record: WordRecord, profile: UUID) {
    let row = NSEntityDescription.insertNewObject(forEntityName: "WordRecordRow", into: context)
    row.setValue(profile, forKey: "profileID")
    row.setValue(record.id, forKey: "id")
    row.setValue(record.date, forKey: "date")
    row.setValue(record.word, forKey: "word")
    row.setValue(Int64(record.generation), forKey: "generation")
    row.setValue(Self.dataVersion, forKey: "dataVersion")
    save()
  }

  func append(_ object: PlacedObject, profile: UUID) {
    let row = NSEntityDescription.insertNewObject(forEntityName: "PlacedObjectRow", into: context)
    row.setValue(profile, forKey: "profileID")
    row.setValue(object.id, forKey: "id")
    row.setValue(object.date, forKey: "date")
    row.setValue(object.word, forKey: "word")
    row.setValue(object.symbol, forKey: "symbol")
    row.setValue(object.kind.rawValue, forKey: "kind")
    row.setValue(Self.dataVersion, forKey: "dataVersion")
    save()
  }

  /// おもちゃばこの「出した」「しまった」を1行足す（D82・D185）。行は消さない。
  func append(_ move: ToyBoxMove, profile: UUID) {
    let row = NSEntityDescription.insertNewObject(forEntityName: "ToyBoxMoveRow", into: context)
    row.setValue(profile, forKey: "profileID")
    row.setValue(move.id, forKey: "id")
    row.setValue(move.date, forKey: "date")
    row.setValue(move.objectID, forKey: "objectID")
    row.setValue(move.action.rawValue, forKey: "action")
    row.setValue(Self.dataVersion, forKey: "dataVersion")
    save()
  }

  /// ステッカーの行を1行足す（手に入れた・貼った・はがした。D190）。行は消さない。
  func append(_ event: StickerEvent, profile: UUID) {
    let row = NSEntityDescription.insertNewObject(forEntityName: "StickerRow", into: context)
    row.setValue(profile, forKey: "profileID")
    row.setValue(event.id, forKey: "id")
    row.setValue(event.date, forKey: "date")
    row.setValue(event.action.rawValue, forKey: "action")
    row.setValue(event.itemID, forKey: "itemID")
    row.setValue(event.sticker, forKey: "sticker")
    row.setValue(event.surface?.rawValue, forKey: "surface")
    row.setValue(event.x, forKey: "x")
    row.setValue(event.y, forKey: "y")
    row.setValue(Self.dataVersion, forKey: "dataVersion")
    save()
  }

  /// 「記録だけリセット」（§6.3）。リセットの印を1行足す。
  func appendReset(profile: UUID) {
    let row = NSEntityDescription.insertNewObject(forEntityName: "ResetMarker", into: context)
    row.setValue(profile, forKey: "profileID")
    row.setValue(UUID(), forKey: "id")
    row.setValue(Date(), forKey: "date")
    row.setValue(Self.dataVersion, forKey: "dataVersion")
    save()
  }

  // MARK: - プロフィール（D16・D19）

  func loadProfiles() -> [Profile] {
    fetch("ProfileRow")
      .sorted {
        ($0.value(forKey: "date") as? Date ?? .distantPast)
          < ($1.value(forKey: "date") as? Date ?? .distantPast)
      }
      .compactMap { row in
        guard let id = row.value(forKey: "id") as? UUID else { return nil }
        return Profile(
          id: id, name: row.value(forKey: "name") as? String ?? "",
          honorific: Profile.Honorific(rawValue: row.value(forKey: "honorific") as? String ?? "")
            ?? .none,
          face: row.value(forKey: "face") as? String ?? "",
          handedness: Profile.Handedness(
            rawValue: row.value(forKey: "handedness") as? String ?? "") ?? .right,
          dailyGoal: Int(row.value(forKey: "dailyGoal") as? Int64 ?? 5),
          penColor: (row.value(forKey: "penColor") as? String).flatMap(PenColor.init(rawValue:)),
          settings: ChildSettings(
            judgePreset: row.value(forKey: "judgePreset") as? String,
            showsEndingHints: row.value(forKey: "showsEndingHints") as? Bool,
            modelSpeed: row.value(forKey: "modelSpeed") as? String,
            largeGrid: row.value(forKey: "largeGrid") as? Bool,
            usesPressure: row.value(forKey: "usesPressure") as? Bool,
            showsSubtitles: row.value(forKey: "showsSubtitles") as? Bool,
            mainCharacter: row.value(forKey: "mainCharacter") as? String))
      }
  }

  /// 保存先が読める状態か（開き直しの間は、読めない。読めないときに「行が無い」と決めない）。
  var canRead: Bool { !container.persistentStoreCoordinator.persistentStores.isEmpty }

  /// その子の行が保存先にあるか。読めなかったとき（開き直しの間など）は、消えたと決めず true（D197）。
  func profileExists(_ id: UUID) -> Bool {
    guard canRead else { return true }
    let request = NSFetchRequest<NSManagedObject>(entityName: "ProfileRow")
    request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
    guard let count = try? context.count(for: request) else { return true }
    return count > 0
  }

  /// プロフィールの行を直す。行が無いときは何も書かず `.missing`（システムに消された子を、
  /// 前の名前のままよみがえらせて、次のアカウントの iCloud に上げない。D197）。
  @discardableResult
  func update(_ profile: Profile) -> ProfileWriteOutcome {
    guard canRead else { return .unreadable }
    let request = NSFetchRequest<NSManagedObject>(entityName: "ProfileRow")
    request.predicate = NSPredicate(format: "id == %@", profile.id as CVarArg)
    // 読めなかったときは、行が無いとは決めない。
    guard let rows = try? context.fetch(request) else { return .unreadable }
    let outcome = ProfileWrite.update(canRead: true, rowExists: !rows.isEmpty)
    guard let existing = rows.first, outcome == .updated else { return outcome }
    // 設定の列には触らない。設定は `updateSettings` だけが書く（D227）。
    write(profile, to: existing)
    return outcome
  }

  /// 子ごとの設定を、変えた項目だけ書く（D227）。`patch` の nil でない項目だけ、行の値と違うときに書く。
  /// ほかの iPad が書いた新しい値を、古い写しで上書きしない（あとから書いた方が勝つ。D88）。
  @discardableResult
  func updateSettings(profile id: UUID, patch: ChildSettings) -> ProfileWriteOutcome {
    guard canRead else { return .unreadable }
    let request = NSFetchRequest<NSManagedObject>(entityName: "ProfileRow")
    request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
    guard let rows = try? context.fetch(request) else { return .unreadable }
    let outcome = ProfileWrite.update(canRead: true, rowExists: !rows.isEmpty)
    guard let existing = rows.first, outcome == .updated else { return outcome }
    writeSettings(patch, to: existing)
    save()
    return outcome
  }

  /// プロフィールの行を足す（子を足す、最初の子を保存する、はじめての流れ。D197）。
  /// 同じ ID の行がすでにあれば、二重にせず直す。
  /// 保存できたら true。
  @discardableResult
  func insert(_ profile: Profile) -> Bool {
    let existing = profileRow(profile.id)
    if let existing {
      // 同じ行が もうあるときは、決めている設定だけ、違うときに書く（D227）。
      writeSettings(profile.settings, to: existing)
      return write(profile, to: existing)
    } else {
      let row = NSEntityDescription.insertNewObject(forEntityName: "ProfileRow", into: context)
      row.setValue(profile.id, forKey: "id")
      row.setValue(Date(), forKey: "date")
      row.setValue(Self.dataVersion, forKey: "dataVersion")
      writeSettings(profile.settings, to: row)
      return write(profile, to: row)
    }
  }

  private func profileRow(_ id: UUID) -> NSManagedObject? {
    let request = NSFetchRequest<NSManagedObject>(entityName: "ProfileRow")
    request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
    return (try? context.fetch(request))?.first
  }

  private func write(_ profile: Profile, to row: NSManagedObject) -> Bool {
    row.setValue(profile.name, forKey: "name")
    row.setValue(profile.honorific.rawValue, forKey: "honorific")
    row.setValue(profile.face, forKey: "face")
    row.setValue(profile.handedness.rawValue, forKey: "handedness")
    row.setValue(Int64(profile.dailyGoal), forKey: "dailyGoal")
    row.setValue(profile.penColor?.rawValue, forKey: "penColor")
    return save()
  }

  /// 設定の列を書く。nil の項目は書かない。行の値と同じなら書かない（D227）。
  private func writeSettings(_ settings: ChildSettings, to row: NSManagedObject) {
    func set(_ value: Any?, _ key: String) {
      guard let value else { return }
      if let current = row.value(forKey: key) as? NSObject, current.isEqual(value) { return }
      row.setValue(value, forKey: key)
    }
    set(settings.judgePreset, "judgePreset")
    set(settings.showsEndingHints, "showsEndingHints")
    set(settings.modelSpeed, "modelSpeed")
    set(settings.largeGrid, "largeGrid")
    set(settings.usesPressure, "usesPressure")
    set(settings.showsSubtitles, "showsSubtitles")
    set(settings.mainCharacter, "mainCharacter")
  }

  /// プロフィールと、その子の記録・まちの物をすべて消す（取り返しのつかない操作。§5.3）。
  func deleteProfile(_ id: UUID) {
    for entity in [
      "CharacterRecordRow", "WordRecordRow", "PlacedObjectRow", "ResetMarker", "WishRow",
      "ToyBoxMoveRow", "StickerRow",
    ] {
      for row in fetch(entity, profile: id) { context.delete(row) }
    }
    for row in fetch("ProfileRow") where row.value(forKey: "id") as? UUID == id {
      context.delete(row)
    }
    save()
  }

  /// 保存できたら true（変えたものが無いときも true）。
  @discardableResult
  private func save() -> Bool {
    guard context.hasChanges else { return true }
    do {
      try context.save()
      lastSaved = Date()
      return true
    } catch {
      Self.lastError = error
      context.rollback()
      return false
    }
  }

  private func fetch(_ entity: String, profile: UUID? = nil) -> [NSManagedObject] {
    let request = NSFetchRequest<NSManagedObject>(entityName: entity)
    if let profile {
      request.predicate = NSPredicate(format: "profileID == %@", profile as CVarArg)
    }
    return (try? context.fetch(request)) ?? []
  }

  /// 行を辞書で読む。`excluding` の項目は読まない（重い項目を避けるため。D194）。
  private func fetchValues(_ entity: String, profile: UUID? = nil, excluding: Set<String> = [])
    -> [[String: Any]]
  {
    let request = NSFetchRequest<NSDictionary>(entityName: entity)
    request.resultType = .dictionaryResultType
    if let description = Self.model.entitiesByName[entity] {
      request.propertiesToFetch = description.attributesByName.keys.filter {
        !excluding.contains($0)
      }
    }
    if let profile {
      request.predicate = NSPredicate(format: "profileID == %@", profile as CVarArg)
    }
    return ((try? context.fetch(request)) ?? []).compactMap { $0 as? [String: Any] }
  }

  /// 同じ ID の行は1つにする（2台から同じ行が届いたとき。D63）。
  private func dedupe<T: Identifiable>(_ items: [T]) -> [T] where T.ID == UUID {
    var seen = Set<UUID>()
    return items.filter { seen.insert($0.id).inserted }
  }

  /// 行の値から記録を作る。線のデータ（`strokes`）は、渡されなければ nil（あとから `loadStrokes`）。
  private static func characterRecord(_ value: (String) -> Any?) -> CharacterRecord? {
    guard let id = value("id") as? UUID,
      let date = value("date") as? Date,
      let stage = CharacterRecord.Stage(rawValue: value("stage") as? String ?? "")
    else { return nil }
    let reasons = (value("reasons") as? String ?? "")
      .split(separator: ",").compactMap { CharacterRecord.Reason(rawValue: String($0)) }
    let strokes = (value("strokes") as? Data).flatMap {
      try? JSONDecoder().decode([[[Double]]].self, from: $0)
    }
    return CharacterRecord(
      id: id, date: date, characterID: value("characterID") as? String ?? "",
      stage: stage, passed: value("passed") as? Bool ?? false,
      rescued: value("rescued") as? Bool ?? false, reasons: reasons,
      word: value("word") as? String, strokes: strokes,
      generation: Int(value("generation") as? Int64 ?? 0))
  }

  // MARK: - データの形

  /// コードで作るデータの形（`.xcdatamodeld` を使わない）。
  static let model: NSManagedObjectModel = {
    func attribute(
      _ name: String, _ type: NSAttributeDescription.AttributeType, optional: Bool = true,
      defaultValue: Any? = nil
    ) -> NSAttributeDescription {
      let a = NSAttributeDescription()
      a.name = name
      a.type = type
      a.isOptional = optional
      a.defaultValue = defaultValue
      if type == .binaryData { a.allowsExternalBinaryDataStorage = true }
      return a
    }
    func entity(_ name: String, _ attributes: [NSAttributeDescription]) -> NSEntityDescription {
      let e = NSEntityDescription()
      e.name = name
      e.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
      e.properties =
        attributes + [
          attribute("id", .uuid), attribute("date", .date),
          attribute("dataVersion", .integer64, optional: false, defaultValue: dataVersion),
          // どの子の行か（D16）。プロフィールの行では使わない。
          attribute("profileID", .uuid),
        ]
      return e
    }
    let model = NSManagedObjectModel()
    model.entities = [
      entity(
        "CharacterRecordRow",
        [
          attribute("characterID", .string), attribute("stage", .string),
          attribute("passed", .boolean, optional: false, defaultValue: false),
          attribute("rescued", .boolean, optional: false, defaultValue: false),
          attribute("reasons", .string), attribute("word", .string),
          attribute("strokes", .binaryData),
          attribute("generation", .integer64, optional: false, defaultValue: 0),
        ]),
      entity(
        "WordRecordRow",
        [
          attribute("word", .string),
          attribute("generation", .integer64, optional: false, defaultValue: 0),
        ]),
      entity(
        "PlacedObjectRow",
        [
          attribute("word", .string), attribute("symbol", .string), attribute("kind", .string),
        ]),
      entity("ResetMarker", []),
      // 子どもの「おねがい」（D160）。D228 で使わなくなった。iCloud の保存先から行は消せないので、
      // 形だけ残す。読まないし、書かない（その子のデータを消すときの掃除だけする）。
      entity("WishRow", [attribute("item", .string)]),
      // おもちゃばこの「出した」「しまった」（D82・D185）。どの物か（`objectID`）と、どちらか（`action`）。
      entity("ToyBoxMoveRow", [attribute("objectID", .uuid), attribute("action", .string)]),
      // ステッカー（D190）。手に入れた・貼った・はがした（`action`）。どのステッカーか（`itemID` = 手に入れた行の ID）、
      // 絵の名前（`sticker`）、貼ったところ（`surface`）と位置（`x`・`y`）。
      entity(
        "StickerRow",
        [
          attribute("action", .string), attribute("itemID", .uuid), attribute("sticker", .string),
          attribute("surface", .string),
          attribute("x", .double, optional: false, defaultValue: 0.0),
          attribute("y", .double, optional: false, defaultValue: 0.0),
        ]),
      entity(
        "ProfileRow",
        [
          attribute("name", .string), attribute("honorific", .string), attribute("face", .string),
          attribute("handedness", .string), attribute("penColor", .string),
          attribute("dailyGoal", .integer64, optional: false, defaultValue: 5),
          // 子ごとの練習の設定（D227）。足しただけで、どれも空でよい（CloudKit の決まり）。
          // 空のときは、この iPad の前の全体の値、それも無ければ最初の値になる。
          attribute("judgePreset", .string), attribute("showsEndingHints", .boolean),
          attribute("modelSpeed", .string), attribute("largeGrid", .boolean),
          attribute("usesPressure", .boolean), attribute("showsSubtitles", .boolean),
          attribute("mainCharacter", .string),
        ]),
    ]
    return model
  }()
}
