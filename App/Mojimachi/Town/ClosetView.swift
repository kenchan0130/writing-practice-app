import PracticeKit
import RecordKit
import SoundKit
import SwiftUI

/// クローゼット（§3.1・D53・D185・D219）。書いた服が、横木にハンガーでかかって、ゆらゆら ゆれる。
/// SwiftUI で組んであるので、画面の大きさに合わせて並び、はみ出した分は上下にすべらせて見る。
/// 横向きは、左に服、右に主人公。服を押すと、大きくゆれて、名前を読む。
struct ClosetView: View {
  private let store = ProgressStore.shared

  /// かかっている服（かいた順）。
  private var clothes: [PlacedObject] {
    store.placed.filter { $0.kind == .clothes }
  }

  var body: some View {
    GeometryReader { proxy in
      let wide = proxy.size.width > proxy.size.height * 1.15
      Group {
        if wide {
          HStack(spacing: 0) {
            rack
            hero(size: min(proxy.size.height * 0.5, 320))
              .frame(width: proxy.size.width * 0.34)
          }
        } else {
          rack
        }
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .accessibilityIdentifier("closetScene")
    .onAppear {
      #if DEBUG
        debugSeedTown(store)
      #endif
    }
  }

  /// 服がかかる棚。服がなければ、案内を出す。
  @ViewBuilder private var rack: some View {
    if clothes.isEmpty {
      VStack(spacing: 16) {
        Spacer()
        SpeechBubble("ふくを かくと、\nここに かかるよ", tail: .down, tilt: -2)
        MainCharacterArt(character: store.mainCharacter, size: 220)
        Spacer()
      }
      .frame(maxWidth: .infinity)
      .accessibilityIdentifier("closetEmpty")
    } else {
      ScrollView {
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 170, maximum: 230), spacing: 0)], spacing: 36
        ) {
          ForEach(Array(clothes.enumerated()), id: \.element.id) { index, object in
            Hanging(object: object, index: index)
          }
        }
        .padding(.horizontal, 32)
        .padding(.top, 24)
        .padding(.bottom, 48)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  private func hero(size: CGFloat) -> some View {
    VStack {
      Spacer()
      MainCharacterArt(character: store.mainCharacter, size: size)
        .padding(.bottom, 56)
    }
    .accessibilityHidden(true)
  }
}

/// 横木にかかった服ひとつ。ゆっくり ゆれて、押すと 大きくゆれて、名前を読む。
private struct Hanging: View {
  var object: PlacedObject
  var index: Int

  @State private var kick = Date.distantPast

  var body: some View {
    Button {
      kick = Date()
      VoicePlayer.shared.speak(object.word)
    } label: {
      TimelineView(.animation(paused: Motion.reduced)) { timeline in
        let t = timeline.date.timeIntervalSinceReferenceDate
        let base = Motion.reduced ? 0 : sin(t * 1.3 + Double(index) * 0.9) * 3.5
        // 押したあと 1.5秒かけて、おさまる ゆれ。
        let since = timeline.date.timeIntervalSince(kick)
        let extra = since < 1.5 && !Motion.reduced ? sin(since * 14) * 16 * exp(-since * 2.4) : 0
        VStack(spacing: 0) {
          // 横木（となりの服とつながる）。
          Capsule()
            .fill(Color(red: 0.55, green: 0.38, blue: 0.22))
            .frame(height: 10)
          cloth
            .rotationEffect(.degrees(base + extra), anchor: .top)
        }
      }
      .frame(minHeight: 104)
      .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel(object.word)
    .accessibilityIdentifier("closetCloth-\(object.word)")
  }

  private var cloth: some View {
    VStack(spacing: 0) {
      // フック。
      Rectangle()
        .fill(Theme.ink.opacity(0.55))
        .frame(width: 4, height: 18)
      Image(WordArt.assetName(for: object.word))
        .resizable()
        .scaledToFit()
        .frame(width: 140, height: 140)
    }
  }
}
