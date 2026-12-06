import PracticeKit
import RecordKit
import SoundKit
import SwiftUI

/// ホーム（D101・D212・D219）。大きなボタンは もじ と ことば の2つだけ（学ぶ所）。
/// 縦向きは、上の列 → キャラクターと吹き出し → もじ・ことば の順。
/// 横向きは、縦横の比で切り替えて、左にキャラクターと吹き出し、右に もじ・ことば を置く。
/// 上の列は、子どもが2人以上のときの名前の切り替え・コレクション・保護者用の歯車（小さく、うすく）。
struct HomeView: View {
  /// おたのしみ ボックスが出ているあいだは、声の字幕を吹き出しに出さない。
  var showsTreatBox: Bool
  var onMoji: () -> Void
  var onKotoba: () -> Void
  var onTown: () -> Void
  /// 使う子の切り替えを開く（確認が要るかどうかは、呼ぶ側が決める）。
  var onSwitchProfile: () -> Void
  /// 保護者用の画面を開く（歯車の2秒の長押し）。
  var onParent: () -> Void
  /// 「コレクション」の ボタンの場所（画面全体の座標）。箱が、ここから飛び出して、ここへ戻る。
  @Binding var treasureFrame: CGRect

  private let store = ProgressStore.shared

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let wide = size.width > size.height * 1.15
      ZStack(alignment: .top) {
        if wide {
          landscape(size)
        } else {
          portrait(size)
        }
        topRow
          .padding(.horizontal, 32)
          .padding(.top, wide ? 28 : 44)
      }
      .frame(width: size.width, height: size.height)
    }
  }

  // MARK: - 縦向き

  private func portrait(_ size: CGSize) -> some View {
    let compact = size.height < 900
    return VStack(spacing: 0) {
      Spacer(minLength: 340)
      HomeCharacter(
        artSize: compact ? 200 : min(max(size.width * 0.42, 260), 380), showsCaption: !showsTreatBox
      )
      Spacer(minLength: 16)
      HStack(spacing: 32) {
        mojiButton(compact: compact, height: compact ? 220 : 300)
        kotobaButton(compact: compact, height: compact ? 220 : 300)
      }
      .padding(.horizontal, 32)
      Spacer(minLength: 40)
    }
    .frame(width: size.width, height: size.height)
  }

  // MARK: - 横向き

  private func landscape(_ size: CGSize) -> some View {
    let top: CGFloat = 200
    let bottom: CGFloat = 40
    let cardHeight = max((size.height - top - bottom - 28) / 2, 150)
    return HStack(spacing: 0) {
      HomeCharacter(
        artSize: min(max(size.height * 0.46, 240), size.width * 0.3), showsCaption: !showsTreatBox
      )
      .frame(maxWidth: .infinity)
      .padding(.top, top - 60)
      VStack(spacing: 28) {
        mojiButton(compact: true, height: cardHeight, wide: true)
        kotobaButton(compact: true, height: cardHeight, wide: true)
      }
      .frame(maxWidth: .infinity)
      .padding(.trailing, 48)
      .padding(.top, top)
      .padding(.bottom, bottom)
    }
    .frame(width: size.width, height: size.height)
  }

  private func mojiButton(compact: Bool, height: CGFloat, wide: Bool = false) -> some View {
    HomeButton(title: "もじ", asset: "part-home-moji", height: height, wide: wide, action: onMoji)
  }

  private func kotobaButton(compact: Bool, height: CGFloat, wide: Bool = false) -> some View {
    HomeButton(
      title: "ことば", asset: "part-home-kotoba", height: height, wide: wide, action: onKotoba)
  }

  // MARK: - 上の列

  private var topRow: some View {
    HStack(alignment: .center) {
      // 使う子が2人以上のときだけ、いまの子の名前を出す（顔の絵は使わない。呼び名で見分ける）。
      Group {
        if store.profiles.profiles.count >= 2 {
          NameSwitcher(name: currentName, action: onSwitchProfile)
        } else {
          Color.clear.frame(width: 104, height: 104)
        }
      }
      .frame(minWidth: 104, alignment: .leading)
      Spacer()
      // コレクション（まち・いえ）: 集めた物が たまる コレクションの場所（D212・D229）。
      // 何も集めていないあいだは、場所だけ空けて かくす（箱の飛び出す位置が動かない）。
      ZStack {
        if showsTown {
          TownEntryButton(action: onTown).transition(.opacity)
        }
      }
      .frame(width: 136, height: 136)
      .animation(Motion.gentle, value: showsTown)
        .onGeometryChange(for: CGRect.self) {
          $0.frame(in: .global)
        } action: {
          treasureFrame = $0
        }
      Spacer()
      HomeGear(action: onParent)
        .frame(minWidth: 104, alignment: .trailing)
    }
  }

  /// コレクションの ボタンを出すか。物かステッカーを1つでも集めたとき。おたのしみ ボックスが出ているあいだも出す（D229）。
  private var showsTown: Bool {
    showsTreatBox || !store.placed.isEmpty || !store.stickers.isEmpty
  }

  private var currentName: String {
    store.currentProfile.map { store.childLabel(of: $0) } ?? String(localized: "こども")
  }
}

/// 使う子の名前の切り替え（子どもが2人以上のとき）。小さな白いカプセルで、押すと、名前の一覧が開く。
private struct NameSwitcher: View {
  var name: String
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Text(name)
          .font(.ui(26, bold: true))
          .foregroundStyle(Theme.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
        Image(systemName: "chevron.down")
          .font(.system(size: 18, weight: .bold))
          .foregroundStyle(Theme.inkSoft)
      }
      .padding(.horizontal, 24)
      .frame(height: 64)
      .frame(maxWidth: 260)
      .background(.white, in: .capsule)
      .softShadow()
      .frame(minWidth: 104, minHeight: 104)
      .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("つかう こを かえる")
    .accessibilityValue(name)
    .accessibilityIdentifier("profileSwitcher")
  }
}

/// 保護者用の入口の歯車（D49）。おとなの物なので、小さく うすく、すみに置く。押せる所は 104pt。
/// 2秒の長押しで開く（§5.3）。押している間は、まわりの輪が2秒で1周する。短く押すと、小さくゆれるだけ。
private struct HomeGear: View {
  var action: () -> Void

  @State private var progress: CGFloat = 0
  @State private var wiggle = false

  var body: some View {
    ZStack {
      Circle()
        .trim(from: 0, to: progress)
        .stroke(Theme.inkSoft, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        .rotationEffect(.degrees(-90))
        .frame(width: 64, height: 64)
      Image(systemName: "gearshape.fill")
        .font(.system(size: 36))
        .foregroundStyle(Theme.ink.opacity(0.35))
        .rotationEffect(.degrees(wiggle ? 22 : 0))
    }
    .frame(width: 104, height: 104)
    .contentShape(.rect)
    .onLongPressGesture(minimumDuration: 2, maximumDistance: 60) {
      progress = 0
      action()
    } onPressingChanged: { pressing in
      if pressing {
        withAnimation(.linear(duration: 2)) { progress = 1 }
      } else {
        withAnimation(.easeOut(duration: 0.15)) { progress = 0 }
      }
    }
    .simultaneousGesture(
      TapGesture().onEnded {
        withAnimation(Motion.pop) { wiggle = true }
        Task {
          try? await Task.sleep(for: .milliseconds(350))
          withAnimation(Motion.pop) { wiggle = false }
        }
      }
    )
    .accessibilityLabel("保護者用の画面")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction { action() }
  }
}

/// ホームの大きなボタン（約104pt 以上。D101）。白いカードに、描いた絵と短い字（D216・D219）。
private struct HomeButton: View {
  var title: LocalizedStringKey
  var asset: String
  var height: CGFloat
  /// 横長（横向きで、右に縦に2つ並べるとき）は、絵を左、字を右にする。
  var wide = false
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      Group {
        if wide {
          HStack(spacing: 24) {
            art(height * 0.78)
            label(44)
          }
        } else {
          VStack(spacing: 8) {
            art(height * 0.62)
            label(48)
          }
        }
      }
      .frame(maxWidth: .infinity, minHeight: height)
      .background(.white, in: .rect(cornerRadius: Theme.Radius.large, style: .continuous))
      .softShadow()
      .contentShape(.rect)
    }
    .buttonStyle(.childPress)
  }

  private func art(_ side: CGFloat) -> some View {
    Image(asset)
      .resizable()
      .scaledToFit()
      .frame(width: side, height: side)
      .accessibilityHidden(true)
  }

  private func label(_ size: CGFloat) -> some View {
    Text(title).font(.ui(size, bold: true)).foregroundStyle(Theme.ink)
  }
}

/// ホームの上の列の「コレクション」（D212・D229）。集めた物が たまる コレクションの場所（まち・いえ）の入口。
private struct TownEntryButton: View {
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: 0) {
        Image("part-tab-machi")
          .resizable()
          .scaledToFit()
          .frame(width: 84, height: 66)
        Text("コレクション").font(.ui(18, bold: true)).foregroundStyle(Theme.ink)
          .lineLimit(1).minimumScaleFactor(0.75)
      }
      .frame(width: 136, height: 136)
      .background(Circle().fill(.white))
      .softShadow()
      .contentShape(.circle)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("コレクション")
    .accessibilityIdentifier("townButton")
  }
}

/// ホームのキャラクター。押すと、手をふる（D212）。夜は、ときどき目をとじる（§3.5）。
/// 声の字幕は、このキャラクターの吹き出しに出す（D216）。吹き出しの言葉は、時間帯と呼び名で変わる（D219）。
private struct HomeCharacter: View {
  /// キャラクターの絵の大きさ。
  var artSize: CGFloat = 220
  /// 声の字幕を、吹き出しに出すか（おたのしみ ボックスが出ているあいだは出さない）。
  var showsCaption = true
  /// はじめての流れで選んだキャラクター（D39）。
  private var character: MainCharacter { ProgressStore.shared.mainCharacter }
  @State private var waving = false
  @State private var hop = false
  @State private var waveTask: Task<Void, Never>?
  /// 同じ時間帯でも、開くたびに言葉が変わる（開いているあいだは同じ）。
  @State private var variant = Int.random(in: 0..<2)

  /// ひとこと。時間帯と、呼び名があるかで決める。
  private func greeting(sleepy: Bool) -> String {
    if showsCaption, let caption = VoicePlayer.shared.caption { return caption }
    if waving { return String(localized: "やあ！") }
    if sleepy { return String(localized: "むにゃ……") }
    let name = ProgressStore.shared.currentProfile?.displayName ?? ""
    switch TownClock.phase() {
    case .morning:
      return variant == 0 || name.isEmpty
        ? String(localized: "おはよう！\nきょうも かこうね")
        : String(localized: "\(name)、\nおはよう！")
    case .day:
      return variant == 0 || name.isEmpty
        ? String(localized: "たのしく\nかこうね！")
        : String(localized: "\(name)、\nなにを かく？")
    case .evening:
      return variant == 0 || name.isEmpty
        ? String(localized: "きょうも\nがんばったね！")
        : String(localized: "\(name)、\nもう すこし かく？")
    case .night:
      return variant == 0
        ? String(localized: "もう おそいね\nすこし かこうか")
        : String(localized: "ふわあ……\nねむいね")
    }
  }

  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { timeline in
      let sleepy =
        TownClock.phase(now: timeline.date).isSleepy
        && Int(timeline.date.timeIntervalSinceReferenceDate) % 9 >= 6
      let line = greeting(sleepy: sleepy)
      // 吹き出しは、キャラクターの上に重ねる（言葉の長さが変わっても、キャラクターやボタンは動かない。D219）。
      Button {
        waving = true
        withAnimation(Motion.pop) { hop = true }
        waveTask?.cancel()
        waveTask = Task {
          try? await Task.sleep(for: .seconds(1.2))
          guard !Task.isCancelled else { return }
          waving = false
          withAnimation(Motion.gentle) { hop = false }
        }
      } label: {
        MainCharacterArt(
          character: character, size: artSize,
          pose: waving ? .wave : sleepy ? .sleep : .normal
        )
        .frame(width: artSize, height: artSize)
        .offset(y: hop ? -16 : 0)
      }
      .buttonStyle(.childPress)
      .overlay(alignment: .top) {
        SpeechBubble(tail: .down, tailOffset: -24, tilt: -2, popKey: line) {
          Text(line)
            .font(.ui(32, bold: true))
            .fixedSize(horizontal: false, vertical: true)
        }
        .animation(nil, value: line)
        .fixedSize()
        // 吹き出しの下のはし（しっぽの先）を、頭の少し下に置く。
        .alignmentGuide(.top) { $0[.bottom] - 18 }
        .allowsHitTesting(false)
      }
      .accessibilityLabel("しゅじんこう")
      .accessibilityIdentifier("homeCharacter")
      .frame(maxWidth: 480)
    }
  }
}
