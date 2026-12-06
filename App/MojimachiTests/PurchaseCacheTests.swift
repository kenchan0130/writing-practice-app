import EntitlementKit
import Foundation
import Testing

@testable import Mojimachi

/// 起動の直後だけ使う、権利の控え（D223）。
@Suite("権利の控え")
struct PurchaseCacheTests {
  private func cache() -> PurchaseCache {
    PurchaseCache(defaults: UserDefaults(suiteName: "PurchaseCacheTests-\(UUID().uuidString)")!)
  }

  @Test("控えがなければ nil")
  func empty() {
    #expect(cache().load() == nil)
  }

  @Test("保存した購入を読める。ひらがなのことばも開く")
  func roundTrip() {
    let cache = cache()
    let purchase = Purchase(
      product: .katakanaPack, originalPurchaseDate: Date(timeIntervalSince1970: 1000))
    cache.save(Entitlements(purchases: [purchase]))
    let loaded = cache.load()
    #expect(loaded?.purchases == [purchase])
    #expect(loaded?.hiraganaWordsOpen == true)
  }

  @Test("取り消された購入は残さない。返金後に保存し直せば、鍵がかかる")
  func refundRelocks() {
    let cache = cache()
    let bought = Purchase(product: .abcPack, originalPurchaseDate: Date())
    cache.save(Entitlements(purchases: [bought]))
    var refunded = bought
    refunded.revoked = true
    cache.save(Entitlements(purchases: [refunded]))
    #expect(cache.load()?.hiraganaWordsOpen == false)
  }
}
