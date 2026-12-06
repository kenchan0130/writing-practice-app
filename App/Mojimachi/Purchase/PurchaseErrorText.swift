import Foundation
import StoreKit

/// 購入・復元の失敗を、保護者に わかる言葉にする（D225）。保護者用の画面にだけ出す（D117）。
/// 何が起きたかと、次に何をすればよいかを、1つの文で伝える。わからない失敗だけ、問い合わせ用の番号を添える。
enum PurchaseErrorText {
  /// 失敗の文。キャンセル（保護者が自分で やめた）は nil（何も出さない）。
  static func message(for error: Error, restoring: Bool = false) -> String? {
    if let error = error as? StoreKitError {
      switch error {
      case .userCancelled:
        return nil
      case .networkError:
        return String(localized: "インターネットに つながっていないようです。通信を確かめて、もう一度試してください。")
      case .notAvailableInStorefront:
        return String(localized: "お使いの国や地域の App Store では、この商品を買えません。")
      case .notEntitled:
        return String(localized: "購入の記録を確かめられませんでした。「購入を復元」を試してください。")
      case .systemError:
        return String(localized: "App Store で問題が起きました。時間をおいて、もう一度試してください。")
      case .unsupported:
        return String(localized: "この iPad では購入できません。iPadOS を新しくしてから試してください。")
      case .unknown:
        return fallback(error, restoring: restoring)
      @unknown default:
        return fallback(error, restoring: restoring)
      }
    }
    if let error = error as? Product.PurchaseError {
      switch error {
      case .purchaseNotAllowed:
        return String(
          localized:
            "この iPad では購入が制限されています。「設定」→「スクリーンタイム」→「コンテンツとプライバシーの制限」で、App Store での購入を確かめてください。"
        )
      case .productUnavailable:
        return String(localized: "この商品は、いまは買えません。時間をおいて、もう一度試してください。")
      default:
        return fallback(error, restoring: restoring)
      }
    }
    let nsError = error as NSError
    if nsError.domain == NSURLErrorDomain {
      return String(localized: "インターネットに つながっていないようです。通信を確かめて、もう一度試してください。")
    }
    return fallback(error, restoring: restoring)
  }

  /// わからない失敗。問い合わせのときに伝えられるよう、短い番号を添える。
  private static func fallback(_ error: Error, restoring: Bool) -> String {
    let nsError = error as NSError
    let code = "\(nsError.domain) \(nsError.code)"
    return restoring
      ? String(localized: "復元できませんでした。時間をおいて試してください。（番号: \(code)）")
      : String(localized: "購入できませんでした。時間をおいて試してください。（番号: \(code)）")
  }
}
