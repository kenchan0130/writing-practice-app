import ContentModel
import PracticeKit
import SoundKit
import SwiftUI

/// はじめての流れの後半: 子どもの体験（D23。約3分）。
/// キャラクターを選ぶ → あいさつ → 最初の1字（みる → なぞる）→ なにが すき？ → 2文字のことば → まち → ホーム。
/// 操作の説明はしない。ことばは短いひらがなで（D26・D150）、呼び名は声で読まない（D28）。
struct OnboardingChildView: View {
  /// ホームへ移る。
  var onFinish: () -> Void

  private enum Step: Int {
    case character
    case greeting
    case letter
    case theme
    case word
    case town
  }

  private let store = ProgressStore.shared
  @State private var step = Step.character
  @State private var activity = WritingActivity()
  @State private var kind: WordKind = .vehicle
  /// 「なにが すき？」で選んだカード（ぽんと大きくなってから、次へ進む）。
  @State private var chosenTheme: WordKind?
  /// 手順の入れ替えの向き（進む・戻る）。
  @State private var navigation = Motion.Navigation()
  @State private var word = ""

  /// 最初の1字は、呼び名の最初の字（なければ「あ」。D46）。
  private let letter = Onboarding.firstLetter(
    nickname: ProgressStore.shared.currentProfile?.name ?? "")

  var body: some View {
    // 手順は、右からすべって入る。「←」で戻るときは、左から（D219）。
    ZStack {
      content
        .id(step)
        .transition(Motion.screenTransition(navigation))
    }
    // 「←」は、ひとつ前の手順へ戻る（最初の手順と、まちには出さない。D101・D216）。
    .overlay(alignment: .topLeading) {
      if showsBack {
        BackButton(activity: activity) { goBack() }
          .padding(.leading, 32)
          .padding(.top, 12)
          .transition(Motion.overlayTransition)
      }
    }
    .animation(Motion.gentle, value: showsBack)
  }

  private var showsBack: Bool { step != .character && step != .town }

  /// 手順を変える。進むときは右から、戻るときは左から入る。
  private func go(to next: Step) {
    navigation.forward = next.rawValue >= step.rawValue
    withAnimation(Motion.screen) { step = next }
  }

  private func goBack() {
    switch step {
    case .greeting: go(to: .character)
    case .letter: go(to: .greeting)
    case .theme: go(to: .letter)
    case .word: go(to: .theme)
    case .character, .town: break
    }
  }

  @ViewBuilder
  private var content: some View {
    switch step {
    case .character:
      characterStep.overlay { CaptionBubble(onScreen: [VoiceLine.onboardingWho.text]) }
    case .greeting:
      greetingStep
    case .letter:
      WritingCanvasView(activity: activity, start: letter) {
        go(to: .theme)
      }
    case .theme:
      themeStep.overlay { CaptionBubble(onScreen: [VoiceLine.onboardingLike.text]) }
    case .word:
      WordWritingView(activity: activity, start: word, locksWord: true) { _ in
        go(to: .town)
      }
      .id(word)
    case .town:
      townStep.overlay { CaptionBubble(onScreen: []) }
    }
  }

  // MARK: - 1 キャラクターを選ぶ

  private var characterStep: some View {
    VStack(spacing: 40) {
      Spacer()
      Text("だれと いっしょに かく？")
        .font(.ui(48, bold: true))
        .foregroundStyle(Theme.ink)
      HStack(spacing: 32) {
        ForEach(MainCharacter.allCases, id: \.self) { character in
          Button {
            store.mainCharacter = character
            go(to: .greeting)
          } label: {
            VStack(spacing: 16) {
              MainCharacterArt(character: character, size: 180)
              Text(character.name).font(.ui(36, bold: true)).foregroundStyle(Theme.ink)
            }
            .padding(24)
            .frame(minWidth: 220, minHeight: 280)
            .background(.white.opacity(0.85), in: .rect(cornerRadius: Theme.Radius.card))
            .softShadow()
          }
          .buttonStyle(.childPress)
          .accessibilityLabel(character.name)
          .accessibilityIdentifier("onboardingCharacter-\(character.rawValue)")
        }
      }
      Spacer()
    }
    .padding(.horizontal, 32)
    .task { VoicePlayer.shared.speak(.onboardingWho) }
  }

  // MARK: - 2 あいさつ

  private var greetingStep: some View {
    GreetingStep(
      character: store.mainCharacter, nickname: store.currentProfile?.displayName ?? ""
    ) {
      go(to: .letter)
    }
  }

  // MARK: - 4 なにが すき？

  private var themeStep: some View {
    VStack(spacing: 40) {
      Spacer()
      HStack(spacing: 24) {
        MainCharacterArt(character: store.mainCharacter, size: 120)
        Text("なにが すき？")
          .font(.ui(56, bold: true))
          .foregroundStyle(Theme.ink)
      }
      HStack(spacing: 28) {
        ForEach(Onboarding.themes, id: \.self) { theme in
          Button {
            choose(theme)
          } label: {
            VStack(spacing: 16) {
              Image(Self.asset(theme))
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 220, maxHeight: 200)
                .accessibilityHidden(true)
              Text(Self.title(theme)).font(.ui(36, bold: true)).foregroundStyle(Theme.ink)
            }
            .padding(.vertical, 28)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 300)
            .background(.white, in: .rect(cornerRadius: Theme.Radius.large, style: .continuous))
            .softShadow()
            .scaleEffect(chosenTheme == theme ? 1.1 : 1)
            .contentShape(.rect)
          }
          .buttonStyle(.childPress)
          .accessibilityLabel(Self.title(theme))
          .accessibilityIdentifier("onboardingTheme-\(theme.rawValue)")
        }
      }
      .frame(maxWidth: 900)
      Spacer()
    }
    .padding(.horizontal, 32)
    .task { VoicePlayer.shared.speak(.onboardingLike) }
  }

  private static func title(_ kind: WordKind) -> String {
    switch kind {
    case .vehicle: "のりもの"
    case .animal: "どうぶつ"
    case .clothes: "ふく"
    case .flyer: "そら"
    case .scenery: "はな"
    case .swimmer: "うみ"
    case .sky: "そら"
    case .plaything: "こうえん"
    case .bodyAction: "からだ"
    case .furniture: "おうち"
    case .seasonal: "きせつ"
    }
  }

  /// 「なにが すき？」のカードの絵（ことばの絵）。
  private static func asset(_ kind: WordKind) -> String {
    switch kind {
    case .vehicle: "word-kuruma"
    case .animal: "word-neko"
    default: "word-fuku"
    }
  }

  /// カードを選ぶ。ぽんと大きくなってから、次へ進む。
  private func choose(_ theme: WordKind) {
    guard chosenTheme == nil else { return }
    kind = theme
    word = Onboarding.starterWord(for: theme)
    withAnimation(Motion.pop) { chosenTheme = theme }
    Task {
      try? await Task.sleep(for: .seconds(UITesting.seconds(0.3, uiTesting: 0.05)))
      // 待っているあいだに子どもが戻った・別の所へ行ったときは、進めない。
      guard step == .theme, chosenTheme == theme else { return }
      go(to: .word)
      chosenTheme = nil
    }
  }

  // MARK: - 6 まち

  private var townStep: some View {
    ZStack(alignment: .bottom) {
      if kind == .clothes {
        ClosetView().background(Theme.background.ignoresSafeArea())
      } else {
        TownView()
      }
      HStack(alignment: .bottom, spacing: 24) {
        MainCharacterArt(character: store.mainCharacter, size: 120)
        Spacer()
        Button {
          onFinish()
        } label: {
          Label("おうちへ", systemImage: "house.fill")
        }
        .buttonStyle(PillButtonStyle(color: Theme.green, minWidth: 240))
        .accessibilityIdentifier("onboardingHome")
      }
      .padding(.horizontal, 48)
      .padding(.bottom, 48)
    }
    .task { VoicePlayer.shared.speak(.onboardingDone) }
  }
}

/// キャラクターが手を振ってあいさつする。画面には呼び名を出す（声では読まない。D28）。
private struct GreetingStep: View {
  var character: MainCharacter
  var nickname: String
  var onNext: () -> Void

  private var line: String {
    VoicePlayer.shared.caption
      ?? (nickname.isEmpty ? String(localized: "こんにちは！") : String(localized: "\(nickname)、こんにちは！"))
  }

  var body: some View {
    VStack(spacing: 32) {
      Spacer()
      // 声の字幕は、この吹き出しに入れる（D216）。
      SpeechBubble(tail: .down, tilt: -2, popKey: line, horizontalPadding: 40, verticalPadding: 24)
      {
        Text(line).font(.ui(52, bold: true))
      }
      .accessibilityIdentifier("onboardingGreeting")
      // 決まった高さの枠に入れる（言葉が変わっても、下のキャラクターやボタンは動かない。D219）。
      .frame(height: 230, alignment: .bottom)
      MainCharacterArt(character: character, size: 300, pose: .wave)
      Button(action: onNext) {
        Label("いこう！", systemImage: "arrow.right.circle.fill")
      }
      .buttonStyle(PillButtonStyle(color: Theme.accent, minWidth: 240))
      .accessibilityIdentifier("onboardingGo")
      Spacer()
    }
    .padding(.horizontal, 32)
    .task { VoicePlayer.shared.speak(.onboardingHello) }
  }
}
