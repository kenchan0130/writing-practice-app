import ContentModel
import EntitlementKit
import SwiftUI

/// 保護者用の画面の「購入」（D95・§5.3・D217）。子どもの画面には価格や購入を出さない（D3）。
/// 文字ごとに1行。「すべての文字」は上に少し大きく置く。
struct PurchaseView: View {
  /// 子どもが鍵のカードから「おとなのひとへ」を押して来たとき、開こうとしたもの（D228）。
  /// あれば、上にひとことを出して、その商品を目立たせる。
  var intent: LockTarget?
  private let purchases = PurchaseStore.shared
  private let store = ProgressStore.shared

  private var entitlements: Entitlements { purchases.entitlements }

  /// まだ鍵のかかっているときだけ、知らせて目立たせる（買ったら消える）。
  private var activeIntent: LockTarget? {
    guard let intent else { return nil }
    switch intent {
    case .script(let script): return entitlements.isUnlocked(script) ? nil : intent
    case .hiraganaWords: return entitlements.hiraganaWordsOpen ? nil : intent
    }
  }

  var body: some View {
    Form {
      intentSection
      headlineSection
      allSection
      Section {
        row(.hiragana)
        row(.katakana)
        row(.abc)
      } header: {
        Text("文字")
      } footer: {
        Text("ひらがな46文字の練習はずっと無料です。ことばは30語まで無料です。ファミリー共有で家族も使えます。")
      }
      if let message = purchases.message {
        Section { Text(message).foregroundStyle(.secondary) }
      }
      Section {
        Button("購入を復元") { Task { await purchases.restore() } }
          .disabled(purchases.isWorking)
      }
    }
    .navigationTitle("購入")
    .parentDetailWidth()
    .animation(.default, value: entitlements.purchases.count)
    .sensoryFeedback(.success, trigger: entitlements.unlockedScriptCount)
    .task { await purchases.refresh() }
  }

  // MARK: - どれを買っても（D223）

  /// 買うと ひらく ひらがなの ことばの数（無料の30語のほか。絵のあるものだけ）。10語きざみで、切り捨てる。
  static var lockedHiraganaWordCount: Int {
    roundedDown(
      WordArt.words.filter {
        $0.entry.script == .hiragana && !FreeWords.contains($0.entry.text)
          && WordArt.hasArt($0.entry.text)
      }.count)
  }

  /// 10語きざみで、切り捨てる（「約」と言って、ふやしすぎない）。
  static func roundedDown(_ count: Int) -> Int { count / 10 * 10 }

  /// 子どもが開こうとしたものを知らせる（D228）。子どもの名前は出さず「お子さま」と言う。
  @ViewBuilder
  private var intentSection: some View {
    if let activeIntent {
      Section {
        Label(
          String(localized: "お子さまが\(activeIntent.wishTitle)を開こうとしました"),
          systemImage: "lock.open.fill"
        )
        .font(.headline)
        .foregroundStyle(Theme.accent)
        .accessibilityIdentifier("purchaseIntent")
      }
    }
  }

  /// 目立たせる行の背景（D228）。
  private static let highlight = Theme.accent.opacity(0.18)

  /// 商品の上の ひとこと。どれを買っても、ひらがなの ことばと しりとりが ひらく（D223）。
  /// ひらがなの ことばの鍵から来たときは、これを目立たせる（D228）。
  private var headlineSection: some View {
    let highlighted = activeIntent == .hiraganaWords
    return Section {
      Text("どれを買っても、ひらがなの ことば 約\(Self.lockedHiraganaWordCount)語と しりとりが ひらきます")
        .font(.headline)
        .accessibilityIdentifier(highlighted ? "purchaseHighlight" : "purchaseHeadline")
    }
    .listRowBackground(highlighted ? Self.highlight : nil)
  }

  // MARK: - すべての文字

  @ViewBuilder
  private var allSection: some View {
    Section {
      VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 14) {
          ForEach(["あ", "ア", "A", "7"], id: \.self) { glyph in
            Text(glyph)
              .font(.system(size: 32, weight: .semibold, design: .rounded))
              .frame(width: 56, height: 56)
              .background(Theme.accent.opacity(0.18), in: .rect(cornerRadius: 14))
          }
        }
        Text("すべての文字").font(.title3.weight(.semibold))
        Text("いまある文字と、これから追加する文字が、すべて使えます。")
          .font(.subheadline).foregroundStyle(.secondary)
        if let offer = allOffer {
          offerControl(offer)
        } else {
          Label("購入済み", systemImage: "checkmark.circle.fill")
            .foregroundStyle(.green)
            .font(.headline)
        }
      }
      .padding(.vertical, 6)
    }
  }

  /// 「すべての文字」の商品（持っている文字によって、ふつうの値段か、1つ購入済みの方の値段か）。
  private var allOffer: ProductID? {
    entitlements.offers.first { $0.isAllOpen }
  }

  /// 価格つきの買うボタン。読めなかったときは金額を出さず、やり直しを1つだけ出す（D193）。
  @ViewBuilder
  private func offerControl(_ id: ProductID) -> some View {
    if let price = purchases.price(id) {
      Button {
        Task { await purchases.buy(id) }
      } label: {
        Text(price).frame(minWidth: 96)
      }
      .buttonStyle(.borderedProminent)
      .disabled(purchases.isWorking)
    } else if purchases.productsFailed {
      HStack {
        Label("読み込めませんでした", systemImage: "exclamationmark.triangle.fill")
          .foregroundStyle(.secondary)
          .symbolRenderingMode(.multicolor)
        Spacer()
        Button("もう一度") { Task { await purchases.refresh() } }
          .buttonStyle(.bordered)
      }
    } else {
      ProgressView()
    }
  }

  // MARK: - 文字ごとの行

  @ViewBuilder
  private func row(_ script: Script) -> some View {
    let owned = entitlements.isUnlocked(script)
    let pack: ProductID? = entitlements.offers.first { $0.script == script }
    let highlighted = activeIntent == .script(script)
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 3) {
        Text(Self.name(script)).font(.headline)
        if script == .hiragana {
          Text("ずっと無料").font(.subheadline).foregroundStyle(.secondary)
        } else if owned {
          Text("すべて使えます").font(.subheadline).foregroundStyle(.secondary)
        } else {
          Text("お試し中（\(Self.trialText(script)) が書けます）")
            .font(.subheadline).foregroundStyle(.secondary)
        }
      }
      Spacer()
      if script == .hiragana || owned {
        Label("購入済み", systemImage: "checkmark.circle.fill")
          .labelStyle(.titleAndIcon)
          .foregroundStyle(.green)
          .font(.subheadline.weight(.semibold))
          .transition(.scale.combined(with: .opacity))
      } else if let pack, let price = purchases.price(pack) {
        Button(price) { Task { await purchases.buy(pack) } }
          .buttonStyle(.bordered)
          .disabled(purchases.isWorking)
      }
    }
    .padding(.vertical, 2)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(highlighted ? "purchaseHighlight" : "")
    .listRowBackground(highlighted ? Self.highlight : nil)
  }

  /// おためしの字を「ニ・ト・ロ・コ・ハ」の形で。ことばは、そのことばが入るまで出さない（D72・D193）。
  private static func trialText(_ script: Script) -> String {
    Trial.characters(for: script).map(String.init).joined(separator: "・")
  }

  static func name(_ script: Script) -> String {
    switch script {
    case .hiragana: String(localized: "ひらがな")
    case .katakana: String(localized: "カタカナ")
    case .abc: String(localized: "アルファベットと数字")
    }
  }

  static func title(_ id: ProductID) -> String {
    switch id {
    case .allOpen: String(localized: "すべての文字")
    case .allOpenForOneOwner: String(localized: "すべての文字（1つ購入済みの方）")
    case .katakanaPack: String(localized: "カタカナ")
    case .abcPack: String(localized: "アルファベットと数字")
    }
  }
}
