import ContentModel
import JudgeKit
import RecordKit
import SwiftUI

/// 書く画面の置き場所の決まり（D218）:
/// - 画面の端 = 出る・移る（「←」と、このパネルの行の表）。字の移り変わりは、この表だけ。
/// - 紙の縁にくっつけた帯 = 紙に効く（もどす・けす・ペン）。
/// - 紙の下のまん中 = 進む（できた！／つぎの もじ。色がつくのは、この1つだけ）。
///
/// 書く場所の横のパネル。その行の字の小さな表と、キャラクターとひとこと・きく・かきじゅん。
/// 横向きでは縦に並べて書く手と反対の側に、縦向きでは「←」の右に1段で出す。
struct WritingPanel: View {
  var model: WritingModel
  var vertical: Bool
  /// 横向きのパネルの幅（画面の幅の割合で決める。D218）。
  var width: CGFloat = 340
  /// 鍵のかかった字を押したとき（やさしく知らせる。D3・D150）。
  var onLockedTap: () -> Void

  /// 縦向きの表の字の押せる大きさ（1.5cm 角以上。D125）。
  private static let rowCell: CGFloat = 80

  /// 横向きの表の字の大きさ。パネルの幅の 3 つ分で、大きいほど押しやすい。
  private var verticalCell: CGFloat {
    let count = model.currentRow?.characters.count ?? 5
    let fitted = (width - 16) / 3
    return min(count > 6 ? 88 : 104, max(Self.rowCell, fitted))
  }

  var body: some View {
    if vertical {
      GeometryReader { proxy in
        ScrollView(.vertical, showsIndicators: false) {
          VStack(spacing: 16) {
            rowTable(columns: 3, cell: verticalCell)
            Spacer(minLength: 16)
            StepPath(model: model, vertical: true)
            WritingHelper(model: model, vertical: true, width: width)
          }
          .padding(.bottom, 16)
          .frame(maxWidth: .infinity, minHeight: proxy.size.height)
        }
        .scrollBounceBehavior(.basedOnSize)
      }
      .frame(width: width)
      // 左上の「←」（ContentView が重ねる）の下から始める（D210）。
      .padding(.top, 116)
    } else {
      // 縦向き: 1段に並べて、書く場所を広く残す。字が多い行は横に送る。
      ScrollViewReader { proxy in
        ScrollView(.horizontal, showsIndicators: false) {
          rowTable(columns: 9, cell: Self.rowCell)
        }
        .clipped()
        .onAppear { if let char = model.currentChar { proxy.scrollTo(char, anchor: .leading) } }
        .onChange(of: model.currentChar) { _, char in
          if let char { withAnimation(Motion.gentle) { proxy.scrollTo(char, anchor: .leading) } }
        }
      }
    }
  }

  // MARK: - 行の表

  @ViewBuilder
  private func rowTable(columns: Int, cell: CGFloat) -> some View {
    if let row = model.currentRow {
      let earned = model.hanamaruIDs
      let count = vertical ? columns : min(row.characters.count, columns)
      LazyVGrid(
        columns: Array(repeating: GridItem(.fixed(cell), spacing: 8), count: count),
        spacing: 8
      ) {
        ForEach(row.characters, id: \.self) { char in
          RowCell(
            char: char, locked: model.isLocked(char),
            current: char == model.currentChar, size: cell,
            hanamaru: model.hasHanamaru(char, in: earned)
          ) {
            if model.isLocked(char) { onLockedTap() } else { model.jump(to: char) }
          }
          .id(char)
        }
      }
    }
  }
}

/// 「きく」（字をもう一度言う）と「みる」（書き順をもう一度見せる）の大きなボタン（D209・D211）。
/// 声は、ここを押したときだけ（ほかは、字が出たときの1回）。押せる部分は 104pt 角。
/// 白地に茶色の絵（色を塗るのは「進む」だけ。D218）。キャラクターの横に置く。
struct LetterActions: View {
  var model: WritingModel

  var body: some View {
    HStack(spacing: 12) {
      SquareActionButton(symbol: "speaker.wave.3.fill", title: "きく") {
        model.announceLetter()
      }
      .accessibilityIdentifier("speakButton")
      SquareActionButton(symbol: "hand.draw.fill", title: "かきじゅん", enabled: model.canWatch) {
        model.watch()
      }
      .accessibilityIdentifier("watchButton")
    }
  }
}

/// 絵と短いひらがなの、104pt 角のボタン。白地に茶色の絵。
struct SquareActionButton: View {
  var symbol: String
  var title: LocalizedStringKey
  /// false のときは、押せず、うすく見せる。
  var enabled = true
  var action: () -> Void

  var body: some View {
    Button {
      action()
    } label: {
      VStack(spacing: 4) {
        Image(systemName: symbol).font(.system(size: 36, weight: .bold))
        // 字は ボタンのふちに つかないよう、左右に すきまを あける（「かきじゅん」も入る幅。D222）。
        Text(title).font(.ui(22, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
          .padding(.horizontal, 10)
      }
      .foregroundStyle(Theme.ink)
      .frame(width: 128, height: 104)
      .background(.white, in: .rect(cornerRadius: Theme.Radius.button))
      .softShadow()
    }
    .buttonStyle(.childPress)
    .disabled(!enabled)
    .opacity(enabled ? 1 : 0.45)
  }
}

/// 書く場所にくっつけて置く道具の帯（D210・D218）。いまの字にだけ効くボタンを、同じ見た目で並べる。
/// 箱は付けない（ボタンが白地・茶色の字なので、入れ物は いらない）。色は付けない。
struct ToolStrip<Content: View>: View {
  var vertical: Bool
  @ViewBuilder var content: () -> Content

  var body: some View {
    let layout =
      vertical ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    layout { content() }
  }
}

/// 道具の帯のボタン。絵が先、短いひらがなを添える。白地に茶色。104pt 以上。
struct ToolStripButton: View {
  var title: LocalizedStringKey
  var systemImage: String
  /// 帯の幅（画面の幅の割合。13インチで広くなる。D218）。
  var width: CGFloat = 104
  var action: () -> Void

  var body: some View {
    Button {
      action()
    } label: {
      VStack(spacing: 4) {
        Image(systemName: systemImage).font(.system(size: 30, weight: .bold))
        Text(title).font(.ui(19, bold: true)).lineLimit(2).multilineTextAlignment(.center)
      }
      .foregroundStyle(Theme.ink)
      .padding(.horizontal, 2)
      .frame(minWidth: width, minHeight: 104)
      .background(.white, in: .rect(cornerRadius: Theme.Radius.button))
      .softShadow()
    }
    .buttonStyle(.childPress)
  }
}

/// 紙の下のまん中に置く、進むボタン（D218）。色がつくのは、画面でこれ1つだけ。
/// `bobbing` のあいだは、ふわふわ上下して、押すのを待つ。
struct GoButton: View {
  var title: LocalizedStringKey
  var systemImage: String
  /// 「できた！」を光らせる（D77）。
  var highlighted = false
  var bobbing = false
  /// せまい画面（iPad mini の縦向き）で、道具やペンと かさならないよう、小さくする。
  var compact = false
  var action: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    TimelineView(.animation(paused: !(bobbing && !reduceMotion && !UITesting.isOn))) { timeline in
      let lift =
        bobbing && !reduceMotion && !UITesting.isOn
        ? sin(timeline.date.timeIntervalSinceReferenceDate * 4.5) * 7 - 7 : 0
      Button(action: action) {
        HStack(spacing: 12) {
          Image(systemName: systemImage).font(.system(size: compact ? 30 : 36, weight: .bold))
          Text(title).font(.ui(compact ? 26 : 30, bold: true)).lineLimit(1).minimumScaleFactor(0.5)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, compact ? 20 : 32)
        .frame(minWidth: compact ? 170 : 240, minHeight: 104)
        .background(Theme.green, in: .rect(cornerRadius: Theme.Radius.button))
        .softShadow()
      }
      .buttonStyle(.childPress)
      .scaleEffect(highlighted ? 1.08 : 1)
      .animation(
        highlighted && !reduceMotion
          ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true) : Motion.gentle,
        value: highlighted
      )
      .offset(y: lift)
    }
  }
}

/// 行の表の字1つ。
private struct RowCell: View {
  var char: Character
  var locked: Bool
  var current: Bool
  var size: CGFloat
  /// はなまるをもらった字は、すみに小さな赤い はなまる（D232）。
  var hanamaru = false
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(String(char))
        .learningCentered(size * 0.52)
        .foregroundStyle(locked ? Theme.inkSoft : Theme.ink)
        .frame(width: size, height: size)
        .background(.white.opacity(locked ? 0.55 : 1), in: .rect(cornerRadius: Theme.Radius.cell))
        .overlay {
          if current {
            RoundedRectangle(cornerRadius: Theme.Radius.cell).stroke(Theme.accent, lineWidth: 5)
          }
        }
        .overlay(alignment: .topTrailing) {
          if hanamaru {
            RedPenMark(rating: .hanamaru, t: 10, side: size * 0.42)
              .padding(4).allowsHitTesting(false)
          }
        }
        .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel(String(char))
    .accessibilityValue(hanamaru ? "はなまる" : "")
    .accessibilityAddTraits(current ? .isSelected : [])
  }
}

/// キャラクターとひとこと・きく・かきじゅん（D134・D150・D216・D218）。
/// 「きく」「みる」は、キャラクターの横に、白地に茶色の絵で置く。
struct WritingHelper: View {
  var model: WritingModel
  var vertical: Bool
  /// 縦に並べるときの幅（吹き出しのしっぽの位置に使う）。
  var width: CGFloat = 340

  @State private var hop: CGFloat = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var celebrating: Bool { model.finishedRating != nil && !model.rescued }

  var body: some View {
    Group {
      if vertical {
        // 横向き: キャラクターと吹き出しを1段に（しっぽはキャラクターへ）。
        // きく・かきじゅんは、仕切りをはさんで下に離す（話しているのはキャラクター。D231）。
        VStack(spacing: 20) {
          HStack(spacing: 8) {
            mascot
            bubble
          }
          Capsule().fill(Theme.inkSoft.opacity(0.25)).frame(height: 3)
          LetterActions(model: model)
        }
      } else {
        HStack(spacing: 8) {
          mascot
          bubble
          Capsule().fill(Theme.inkSoft.opacity(0.25)).frame(width: 3, height: 80)
            .padding(.horizontal, 12)
          LetterActions(model: model)
        }
      }
    }
    .onChange(of: celebrating) { _, now in
      if now { hopTwice() }
    }
    .onChange(of: model.nudges) { _, _ in hopTwice() }
  }

  private var mascot: some View {
    MainCharacterArt(
      character: ProgressStore.shared.mainCharacter, size: vertical ? 84 : 84,
      pose: celebrating ? .happy : .normal
    )
    .offset(y: hop)
  }

  /// 書けたとき、キャラクターが2回ぴょんと跳ねる。
  private func hopTwice() {
    guard !reduceMotion else { return }
    Task {
      for height in [-30.0, -18.0] {
        withAnimation(.easeOut(duration: 0.16)) { hop = height }
        try? await Task.sleep(for: .seconds(0.16))
        withAnimation(.easeIn(duration: 0.16)) { hop = 0 }
        try? await Task.sleep(for: .seconds(0.2))
      }
    }
  }

  /// ひとこと。声の字幕が出ているあいだは、字幕の文に入れ替わる（字幕を別に出さない。D216）。
  private var bubble: some View {
    let line = VoicePlayer.shared.caption ?? model.guidance
    return SpeechBubble(
      tail: .left, tailOffset: 0, tilt: 0, popKey: line,
      horizontalPadding: 16, verticalPadding: 10
    ) {
      Text(line).font(.ui(vertical ? 22 : 24, bold: true))
        .lineLimit(3).minimumScaleFactor(0.7)
    }
    // 吹き出しの言葉の長さで、ほかのボタンが動かないよう、場所を決めて取っておく（D218）。
    // 高さを固定にして、中で折り返す・縮める。しっぽは、すぐ左のキャラクターに向ける（D231）。
    .frame(
      maxWidth: .infinity, minHeight: vertical ? 120 : 104, maxHeight: vertical ? 120 : 104,
      alignment: .leading)
  }
}
