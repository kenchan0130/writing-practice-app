import Foundation
import StoreKit
import Testing

@testable import Mojimachi

/// 購入・復元の失敗の文（D225）。
@Suite("購入の失敗の文")
struct PurchaseErrorTextTests {
  @Test("キャンセルは何も出さない")
  func cancelled() {
    #expect(PurchaseErrorText.message(for: StoreKitError.userCancelled) == nil)
    #expect(PurchaseErrorText.message(for: StoreKitError.userCancelled, restoring: true) == nil)
  }

  @Test("通信の失敗は、通信を確かめるよう伝える")
  func network() throws {
    let urlError = URLError(.notConnectedToInternet)
    let fromStoreKit = try #require(
      PurchaseErrorText.message(for: StoreKitError.networkError(urlError)))
    let fromURL = try #require(PurchaseErrorText.message(for: urlError))
    #expect(fromStoreKit.contains("通信"))
    #expect(fromStoreKit == fromURL)
  }

  @Test("スクリーンタイムの制限は、設定の場所を伝える")
  func notAllowed() throws {
    let text = try #require(
      PurchaseErrorText.message(for: Product.PurchaseError.purchaseNotAllowed))
    #expect(text.contains("スクリーンタイム"))
  }

  @Test("わからない失敗は、問い合わせ用の番号を添える。復元のときは復元の文")
  func unknown() throws {
    let error = NSError(domain: "TestDomain", code: 42)
    let buying = try #require(PurchaseErrorText.message(for: error))
    let restoring = try #require(PurchaseErrorText.message(for: error, restoring: true))
    #expect(buying.contains("TestDomain 42"))
    #expect(buying.hasPrefix("購入"))
    #expect(restoring.hasPrefix("復元"))
  }

  @Test("理由ごとの文は、どれも空でなく、番号を付けない")
  func specific() {
    let errors: [Error] = [
      StoreKitError.notAvailableInStorefront, StoreKitError.notEntitled,
      StoreKitError.systemError(NSError(domain: "x", code: 1)), StoreKitError.unsupported,
      Product.PurchaseError.productUnavailable,
    ]
    for error in errors {
      let text = PurchaseErrorText.message(for: error) ?? ""
      #expect(!text.isEmpty)
      #expect(!text.contains("番号"))
    }
  }
}
