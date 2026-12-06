import PracticeKit
import RecordKit
import SoundKit
import SwiftUI

/// クローゼット（§3.1・D53・D185・D219）。書いた服が、横木にハンガーでかかって、ゆらゆら ゆれる。
/// SwiftUI で組んであるので、画面の大きさに合わせて並び、はみ出した分は上下にすべらせて見る。
/// 横向きは、左に服、右に主人公。縦向きは、主人公が右下に立つ。
/// 服を押すと、大きくゆれて、主人公が名前を言う（吹き出しは主人公から出す。画面の上の字幕は出さない。D222）。
struct ClosetView: View {
  private let store = ProgressStore.shared

  /// かかっている服（かいた順）。
  private var clothes: [PlacedObject] {
    store.placed.filter { $0.kind == .clothes }
  }

  var body: some View {
    VStack(spacing: 0) {
      // 見出し: ずかんの表紙と同じ形の、たんすの色の帯（ここが クローゼットだと分かるように。D222）。
      ClosetCover()
        .padding(.leading, BackButton.size + 16)
        .padding(.horizontal, 32)
        .padding(.top, 12)
      closetBody
    }
    .accessibilityIdentifier("closetScene")
    .onAppear {
      #if DEBUG
        debugSeedTown(store)
      #endif
    }
  }

  private var closetBody: some View {
    GeometryReader { proxy in
      let wide = proxy.size.width > proxy.size.height * 1.15
      Group {
        if clothes.isEmpty {
          rack(bottomRoom: 48)
        } else if wide {
          HStack(spacing: 0) {
            rack(bottomRoom: 48)
            hero(size: min(proxy.size.height * 0.42, 280))
              .frame(width: proxy.size.width * 0.34)
          }
        } else {
          // 主人公は右下。服の列は、いちばん下まで送ると 主人公の上に出る。
          rack(bottomRoom: Self.portraitHero + 48)
            .overlay(alignment: .bottomTrailing) {
              hero(size: Self.portraitHero)
                .frame(width: min(proxy.size.width * 0.6, 460))
                .padding(.trailing, 24)
            }
        }
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
  }

  /// 縦向きの主人公の大きさ。
  private static let portraitHero: CGFloat = 170

  /// 服がかかる棚。服がなければ、案内を出す（案内に主人公がいるので、別の主人公は出さない）。
  @ViewBuilder private func rack(bottomRoom: CGFloat) -> some View {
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
        .padding(.bottom, bottomRoom)
      }
      .scrollBounceBehavior(.basedOnSize)
      .childScrollBar()
    }
  }

  /// 主人公。服を押すと、その名前を吹き出しで言う。吹き出しは主人公の上の決まった場所に出し、主人公は動かない。
  private func hero(size: CGFloat) -> some View {
    let said = VoicePlayer.shared.caption
    return VStack(spacing: 4) {
      Spacer(minLength: 0)
      ZStack(alignment: .bottom) {
        if let said {
          SpeechBubble(tail: .down, tilt: -2, popKey: said) {
            Text(verbatim: said).font(.learning(40))
          }
          .transition(.scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
        }
      }
      .frame(height: 150, alignment: .bottom)
      .animation(Motion.pop, value: said)
      MainCharacterArt(character: store.mainCharacter, size: size)
        .padding(.bottom, 32)
    }
    .accessibilityHidden(true)
    .allowsHitTesting(false)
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

/// クローゼットの見出し（D222）。ずかんの表紙と同じ高さ・形で、色は たんすの水色。題と、たんすの絵。
private struct ClosetCover: View {
  var body: some View {
    HStack(spacing: 20) {
      // 題は「クローゼット」だけ（「わたしの」は いらない。D222）。
      Text("クローゼット")
        .font(.ui(46, bold: true))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .shadow(color: Color(red: 0.16, green: 0.36, blue: 0.6).opacity(0.5), radius: 0, y: 4)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("closetTitle")
      Image("part-closet-tansu")
        .resizable()
        .scaledToFit()
        .frame(width: 104, height: 104)
        .accessibilityHidden(true)
    }
    .padding(.horizontal, 32)
    .frame(maxWidth: .infinity)
    .frame(height: ZukanView.coverHeight)
    .background(
      RoundedRectangle(cornerRadius: 36)
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0.62, green: 0.84, blue: 0.98), Color(red: 0.42, green: 0.70, blue: 0.93),
            ],
            startPoint: .top, endPoint: .bottom))
    )
    .overlay(RoundedRectangle(cornerRadius: 36).stroke(.white.opacity(0.85), lineWidth: 6))
  }
}
