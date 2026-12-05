import JudgeKit
import PracticeKit
import RecordKit
import SwiftUI

/// はじめての流れの前半: おとなの設定（D23。約1分）。
/// おとなだけが見る画面なので、ふつうの日本語で書く（D157）。どの画面も飛ばせる。
struct OnboardingAdultView: View {
  var onFinish: () -> Void

  private enum Page: Int, CaseIterable {
    case profile
    case judge
    case parentArea
    case handoff
  }

  @Bindable private var store = ProgressStore.shared
  @State private var page = Page.profile
  @State private var profile: Profile =
    ProgressStore.shared.currentProfile
    ?? Profile(name: "", face: ProgressStore.faces[0])
  /// 「次へ」で呼び名などを決めた。保存は、iCloud の選び方を決めたあと（「はじめる」）にする（D194）。
  @State private var profileConfirmed = false
  @FocusState private var nicknameFocused: Bool
  /// ページの入れ替えの向き（進む・戻る）。
  @State private var navigation = Motion.Navigation()

  var body: some View {
    VStack(spacing: 0) {
      pageDots
        .padding(.top, 24)
      // 中身と、ボタンは、1つの列に入れて、真ん中に置く。ページは横にすべる（D219）。
      ZStack {
        GeometryReader { proxy in
          ScrollView {
            VStack(alignment: .leading, spacing: 24) {
              Group {
                switch page {
                case .profile: profilePage
                case .judge: judgePage
                case .parentArea: parentAreaPage
                case .handoff: handoffPage
                }
              }
              buttons
                .padding(.top, 12)
            }
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            .padding(.horizontal, 32)
            .padding(.vertical, 24)
          }
          .scrollBounceBehavior(.basedOnSize)
          .scrollDismissesKeyboard(.immediately)
        }
        .id(page)
        .transition(Motion.screenTransition(navigation))
      }
      .clipped()
    }
    .foregroundStyle(Theme.ink)
    // キーボードが出ても、下のボタンは動かさない（ほかの部分と重ならないように。D208）。
    .ignoresSafeArea(.keyboard, edges: .bottom)
    .contentShape(Rectangle())
    .onTapGesture { nicknameFocused = false }
  }

  // MARK: - 進み具合

  private var pageDots: some View {
    HStack(spacing: 10) {
      ForEach(Page.allCases, id: \.rawValue) { item in
        Circle()
          .fill(item == page ? Theme.accent : Theme.accent.opacity(0.25))
          .frame(width: 12, height: 12)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(page.rawValue + 1) / \(Page.allCases.count)")
  }

  // MARK: - 1 お子さんのプロフィール

  private var profilePage: some View {
    Group {
      VStack(alignment: .leading, spacing: 8) {
        // 子ども向けの ひらがなの言葉は、小さく上に（おとなの題は、ふつうの日本語で。D157・D219）。
        Text("おとなのひとと いっしょに はじめてね")
          .font(.callout.weight(.semibold))
          .foregroundStyle(Theme.inkSoft)
        Text("お子さんのこと")
          .font(.largeTitle.bold())
          .accessibilityAddTraits(.isHeader)
        Text("最初に、お子さんのことを教えてください。どれも飛ばせて、あとから保護者用の画面で変えられます。")
          .foregroundStyle(.secondary)
      }
      VStack(alignment: .leading, spacing: 12) {
        Text("呼び名").font(.headline)
        TextField(
          "", text: $profile.name,
          prompt: Text("ひらがなで（例: ゆうと）").foregroundStyle(Theme.inkSoft)
        )
        .font(.ui(30, bold: true))
        .padding(.horizontal, 20)
        .frame(height: 68)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Theme.Radius.cell))
        .overlay {
          RoundedRectangle(cornerRadius: Theme.Radius.cell)
            .stroke(
              nicknameFocused ? Theme.accent : Theme.ink.opacity(0.45),
              lineWidth: nicknameFocused ? 4 : 2)
        }
        .focused($nicknameFocused)
        .submitLabel(.done)
        .onSubmit { nicknameFocused = false }
        .autocorrectionDisabled()
        .accessibilityLabel("呼び名")
        .accessibilityIdentifier("onboardingNickname")
        HStack(spacing: 12) {
          ForEach(Profile.Honorific.allCases, id: \.self) { honorific in
            honorificPill(honorific)
          }
        }
        if !profile.displayName.isEmpty {
          Text("画面では「\(profile.displayName)」と出ます（声では読みません）。")
            .font(.footnote).foregroundStyle(.secondary)
        }
      }
      VStack(alignment: .leading, spacing: 12) {
        Text("利き手").font(.headline)
        HStack(spacing: 16) {
          handCard(.left, title: String(localized: "左手"))
          handCard(.right, title: String(localized: "右手"))
        }
      }
    }
  }

  /// 呼び名の敬称（くん・ちゃん・さん・なし）のボタン（D208）。
  private func honorificPill(_ honorific: Profile.Honorific) -> some View {
    let selected = profile.honorific == honorific
    let title = honorific == .none ? String(localized: "なし") : honorific.suffix
    return Button {
      profile.honorific = honorific
      nicknameFocused = false
    } label: {
      Text(title)
        .font(.ui(24, bold: true))
        .frame(maxWidth: .infinity, minHeight: 60)
        .foregroundStyle(selected ? Color.white : Theme.ink)
        .background(
          selected ? Theme.accent : Color.white,
          in: RoundedRectangle(cornerRadius: Theme.Radius.cell)
        )
        .overlay {
          RoundedRectangle(cornerRadius: Theme.Radius.cell)
            .stroke(selected ? Theme.accent : Theme.ink.opacity(0.35), lineWidth: selected ? 4 : 2)
        }
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }

  /// 利き手のカード。左手を左に、右手を右に置く（D208）。
  private func handCard(_ hand: Profile.Handedness, title: String) -> some View {
    let selected = profile.handedness == hand
    return Button {
      profile.handedness = hand
      nicknameFocused = false
    } label: {
      VStack(spacing: 8) {
        Image(systemName: "hand.raised.fill")
          .font(.system(size: 56))
          .scaleEffect(x: hand == .left ? -1 : 1, y: 1)
        Text(title).font(.ui(24, bold: true))
      }
      .frame(maxWidth: .infinity, minHeight: 130)
      .foregroundStyle(selected ? Color.white : Theme.ink)
      .background(
        selected ? Theme.accent : Color.white,
        in: RoundedRectangle(cornerRadius: Theme.Radius.cell)
      )
      .overlay {
        RoundedRectangle(cornerRadius: Theme.Radius.cell)
          .stroke(selected ? Theme.accent : Theme.ink.opacity(0.35), lineWidth: selected ? 4 : 2)
      }
      .overlay(alignment: .topTrailing) {
        if selected {
          Image(systemName: "checkmark.circle.fill")
            .font(.title2).foregroundStyle(.white).padding(10)
        }
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .accessibilityIdentifier("onboardingHand-\(hand == .left ? "left" : "right")")
  }

  // MARK: - 2 判定のきびしさ

  private var judgePage: some View {
    Group {
      VStack(alignment: .leading, spacing: 8) {
        Text("判定の厳しさ").font(.largeTitle.bold())
          .accessibilityAddTraits(.isHeader)
        Text("迷ったときは「はじめて」のままで大丈夫です。上達したら、保護者用の画面でお知らせします。")
          .foregroundStyle(.secondary)
      }
      VStack(spacing: 12) {
        ForEach(JudgePreset.allCases, id: \.self) { preset in
          presetCard(preset)
        }
      }
    }
  }

  private func presetCard(_ preset: JudgePreset) -> some View {
    let selected = store.preset == preset
    return Button {
      store.preset = preset
    } label: {
      HStack(alignment: .top, spacing: 16) {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
          .font(.title2)
          .foregroundStyle(selected ? Theme.accent : Color.secondary)
        VStack(alignment: .leading, spacing: 4) {
          Text(preset.title).font(.title3.bold())
          Text(preset.detail).font(.callout).foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
        }
        Spacer(minLength: 0)
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(.white.opacity(0.85), in: .rect(cornerRadius: 20))
      .overlay {
        RoundedRectangle(cornerRadius: 20)
          .stroke(selected ? Theme.accent : Color.clear, lineWidth: 3)
      }
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .accessibilityIdentifier("onboardingPreset-\(preset.rawValue)")
  }

  // MARK: - 3 保護者用の画面と iCloud

  private var parentAreaPage: some View {
    Group {
      Text("保護者用の画面").font(.largeTitle.bold())
        .accessibilityAddTraits(.isHeader)
      HStack(alignment: .center, spacing: 20) {
        // ホームの歯車と同じ見た目（小さく、うすい）。
        Image(systemName: "gearshape.fill")
          .font(.system(size: 36))
          .foregroundStyle(Theme.ink.opacity(0.35))
          .frame(width: 88, height: 88)
          .background(.white, in: .circle)
        VStack(alignment: .leading, spacing: 6) {
          Text("ホーム画面の歯車を、2秒間長押しすると開きます。")
            .font(.title3.bold())
          Text("お子さんが間違って開かないように、かけ算の確認があります。学習記録や判定の変更は、ここから行います。")
            .foregroundStyle(.secondary)
        }
      }
      HStack(alignment: .center, spacing: 20) {
        Image(systemName: "person.2.fill")
          .font(.system(size: 36))
          .foregroundStyle(Theme.ink.opacity(0.35))
          .frame(width: 88, height: 88)
          .background(.white, in: .circle)
        Text("ほかのお子さんは、保護者用の画面の「子どもたち」から追加できます（最大6人）。")
      }
      VStack(alignment: .leading, spacing: 12) {
        Label("記録は この iPad と あなたの iCloud にだけ保存します", systemImage: "lock.fill")
          .font(.headline)
        Toggle("iCloud に保存する", isOn: $store.syncsWithICloud)
          .accessibilityIdentifier("onboardingICloud")
          .onChange(of: store.syncsWithICloud) { store.applySyncChoiceNow() }
        Text("ここで選んだあとで、お子さんの呼び名などを保存します。あとから「学習記録の管理」で変えられます。")
          .font(.footnote).foregroundStyle(.secondary)
      }
      .padding(16)
      .background(.white.opacity(0.85), in: .rect(cornerRadius: 20))
    }
  }

  // MARK: - 4 わたす

  private var handoffPage: some View {
    VStack(spacing: 24) {
      // 待っている3人のキャラクター。
      HStack(alignment: .bottom, spacing: 8) {
        ForEach(MainCharacter.allCases, id: \.self) { character in
          MainCharacterArt(character: character, size: 150)
        }
      }
      .accessibilityHidden(true)
      Text("お子さんに iPad をわたしてください")
        .font(.largeTitle.bold())
        .multilineTextAlignment(.center)
        .accessibilityAddTraits(.isHeader)
      Text("ここからは、お子さんが自分で進めます。")
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity)
  }

  // MARK: - ボタン

  /// 主なボタンは、列の幅いっぱい。「もどる」「スキップ」は、字だけのボタン。
  private var buttons: some View {
    VStack(spacing: 8) {
      switch page {
      case .profile:
        primary("次へ", id: "onboardingNext") {
          // まだ保存しない。iCloud にするかを決めたあと（「はじめる」）に保存する（D194）。
          profileConfirmed = true
          move(by: 1)
        }
        textButton("スキップ", id: "onboardingSkip") { move(by: 1) }
      case .judge:
        primary("次へ", id: "onboardingNext") { move(by: 1) }
        textButton("もどる", id: "onboardingBack") { move(by: -1) }
      case .parentArea:
        primary("次へ", id: "onboardingNext") { move(by: 1) }
        textButton("もどる", id: "onboardingBack") { move(by: -1) }
      case .handoff:
        // 子どもが押すので、大きな丸いボタン（押せる所は 104pt 以上）。
        Button {
          if profileConfirmed { store.applyOnboardingProfile(profile) }
          store.finishAdultOnboarding()
          onFinish()
        } label: {
          Text("はじめる")
        }
        .buttonStyle(PillButtonStyle(color: Theme.accent, minWidth: 320))
        .accessibilityIdentifier("onboardingStart")
        .frame(maxWidth: .infinity)
      }
    }
  }

  private func primary(_ title: LocalizedStringKey, id: String, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      Text(title).frame(maxWidth: .infinity)
    }
    .buttonStyle(.borderedProminent)
    .controlSize(.extraLarge)
    .tint(Theme.accent)
    .foregroundStyle(.white)
    .accessibilityIdentifier(id)
  }

  private func textButton(_ title: LocalizedStringKey, id: String, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      Text(title)
        .font(.headline)
        .foregroundStyle(Theme.inkSoft)
        .frame(maxWidth: .infinity, minHeight: 56)
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier(id)
  }

  private func move(by delta: Int) {
    guard let next = Page(rawValue: page.rawValue + delta) else { return }
    navigation.forward = delta > 0
    withAnimation(Motion.screen) { page = next }
  }
}
