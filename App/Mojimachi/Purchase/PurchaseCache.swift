import EntitlementKit
import Foundation

/// 最後に確かめた権利の控え（D223）。App Store の読み込みが終わる前の、起動の直後だけ使う。
/// この端末の `UserDefaults` にだけ置く（iCloud には上げない）。読み込めた結果がいつも勝つ。
struct PurchaseCache {
  static let key = "purchaseCache.v1"
  var defaults: UserDefaults = .standard

  /// 取り消されていない購入だけを残す。
  func save(_ entitlements: Entitlements) {
    let active = entitlements.purchases.filter { !$0.revoked }
    guard let data = try? JSONEncoder().encode(active) else { return }
    defaults.set(data, forKey: Self.key)
  }

  /// 控えがなければ nil。
  func load() -> Entitlements? {
    guard let data = defaults.data(forKey: Self.key),
      let purchases = try? JSONDecoder().decode([Purchase].self, from: data)
    else { return nil }
    return Entitlements(purchases: purchases)
  }
}
