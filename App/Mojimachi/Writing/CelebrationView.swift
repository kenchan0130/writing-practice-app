import JudgeKit
import PracticeKit
import SwiftUI

/// 書けたときのごほうび（D152・D218）。画面を暗くせず、書いた紙の上に出す。
/// 子どもの字の上に、赤ペンで はなまるを手描きの線で描く。星とほめ言葉は、紙の上の縁から ぽんと出る。
/// 紙ふぶきは紙のまわりだけ。`compact` は、ことばの1字ごとの小さなごほうび（紙ふぶきと音はなし）。
struct PaperCelebration: View {
  var rating: Rating
  /// すうじ あそび: まちに出したりんごの数（D45・D67）。0 なら出さない。
  var apples = 0
  var compact = false
  /// 確かめ用: この秒数で止めて見せる。nil なら動かす。
  var frozenAt: Double?

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var started = Date()

  static func praise(_ rating: Rating) -> String {
    switch rating {
    case .maru: "いいね！"
    case .nijumaru: "すごい！"
    case .hanamaru: "かんぺき！"
    }
  }

  static func stars(_ rating: Rating) -> Int {
    switch rating {
    case .maru: 1
    case .nijumaru: 2
    case .hanamaru: 3
    }
  }

  var body: some View {
    GeometryReader { proxy in
      let side = min(proxy.size.width, proxy.size.height)
      TimelineView(.animation(paused: reduceMotion || frozenAt != nil)) { timeline in
        let t = reduceMotion ? 10 : (frozenAt ?? timeline.date.timeIntervalSince(started))
        ZStack {
          RedPenMark(rating: rating, t: t, side: side)
          if apples > 0 { applesRow(t: t, side: side) }
        }
        .frame(width: proxy.size.width, height: proxy.size.height)
        .overlay(alignment: .top) { praisePill(t: t, side: side) }
        .overlay {
          if !reduceMotion, !compact {
            // 紙ふぶきは、紙のまわりだけ（画面全体には降らせない）。
            Confetti(time: t)
              .frame(width: side + 160, height: side + 160)
          }
        }
      }
    }
    .allowsHitTesting(false)
    .onAppear {
      guard !compact else { return }
      SoundPlayer.shared.play(.sparkle)
      if !reduceMotion {
        Task {
          try? await Task.sleep(for: .seconds(0.45))
          SoundPlayer.shared.play(.confetti)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Self.praise(rating))
  }

  /// 紙の上の縁から ぽんと出る、星とほめ言葉（紙の中。上の段のボタンにかぶらない）。
  private func praisePill(t: Double, side: CGFloat) -> some View {
    let appear = min(max((t - 0.5) / 0.35, 0), 1)
    let unit = max(min(side / 640, 1.2), 0.55)
    return HStack(spacing: 12 * unit) {
      HStack(spacing: 4 * unit) {
        ForEach(0..<3, id: \.self) { index in
          let shown = index < Self.stars(rating)
          let pop = min(max((t - 0.55 - Double(index) * 0.15) / 0.25, 0), 1)
          Image(systemName: shown ? "star.fill" : "star")
            .font(.system(size: 38 * unit, weight: .bold))
            .foregroundStyle(shown ? Theme.yellow : Theme.inkSoft.opacity(0.4))
            .scaleEffect(shown ? 0.4 + 0.6 * pop + 0.25 * sin(pop * .pi) : 1)
            .opacity(shown ? pop : 1)
        }
      }
      if !compact {
        Text(Self.praise(rating))
          .font(.ui(40 * unit, bold: true))
          .foregroundStyle(Theme.ink)
      }
    }
    .padding(.horizontal, 24 * unit)
    .frame(minHeight: 72 * unit)
    .fixedSize()
    .background(.white, in: .capsule)
    .softShadow()
    // 縁に半分かかる。下から ぽんと上がる。
    .scaleEffect(0.5 + 0.5 * appear, anchor: .top)
    .opacity(appear)
    .padding(.top, 14)
  }

  private func applesRow(t: Double, side: CGFloat) -> some View {
    HStack(spacing: 8) {
      ForEach(0..<apples, id: \.self) { index in
        let appear = min(max((t - 0.7 - Double(index) * 0.1) / 0.25, 0), 1)
        Image(WordArt.assetName(for: NumberPlay.appleWord))
          .resizable().scaledToFit()
          .frame(width: 52, height: 52)
          .scaleEffect(0.4 + 0.6 * appear + 0.25 * sin(appear * .pi))
          .opacity(appear)
      }
    }
    .frame(maxHeight: .infinity, alignment: .bottom)
    .padding(.bottom, 44)
    .accessibilityHidden(true)
    .accessibilityIdentifier("apples")
  }
}

/// 赤ペンで手描きした まる（D218）。ぐるっと描き、書き終わりは少し重なる。
/// はなまるは外にはなびら、にじゅうまるは二重の丸。機械で描いた丸でなく、ゆれのある線。
private struct RedPenMark: View {
  var rating: Rating
  var t: Double
  var side: CGFloat

  var body: some View {
    let unit = side
    let width = max(unit * 0.022, 7)
    let main = min(max(t / 0.55, 0), 1)
    ZStack {
      switch rating {
      case .maru:
        PenCircle(radius: unit * 0.33, start: -2.3)
          .trim(from: 0, to: main)
          .stroke(
            Theme.red, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
      case .nijumaru:
        PenCircle(radius: unit * 0.35, start: -2.3)
          .trim(from: 0, to: main)
          .stroke(
            Theme.red, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        PenCircle(radius: unit * 0.25, start: -2.0)
          .trim(from: 0, to: min(max((t - 0.5) / 0.4, 0), 1))
          .stroke(
            Theme.red, style: StrokeStyle(lineWidth: width * 0.8, lineCap: .round, lineJoin: .round)
          )
      case .hanamaru:
        PenCircle(radius: unit * 0.23, start: -2.3)
          .trim(from: 0, to: main)
          .stroke(
            Theme.red, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        // はなびら（外のまわりに小さな丸を、順に描く）。
        ForEach(0..<8, id: \.self) { index in
          let angle = Double(index) / 8 * 2 * .pi - .pi / 2
          let petal = unit * 0.055
          let distance = unit * 0.23 + petal * 0.75
          PenCircle(radius: petal, start: angle + .pi - 0.6)
            .trim(from: 0, to: min(max((t - 0.5 - Double(index) * 0.05) / 0.2, 0), 1))
            .stroke(
              Theme.red,
              style: StrokeStyle(lineWidth: width * 0.75, lineCap: .round, lineJoin: .round)
            )
            .offset(x: cos(angle) * distance, y: sin(angle) * distance)
        }
      }
    }
    .opacity(0.9)
    .frame(width: side, height: side)
    .accessibilityHidden(true)
  }
}

/// 手で描いた ようなゆれのある丸。始めと終わりは少しずれて重なる（1周と少し）。
private nonisolated struct PenCircle: Shape {
  var radius: CGFloat
  /// 描き始めの角（ラジアン。0 が右、プラスは時計まわり）。
  var start: Double
  var turns = 1.07

  func path(in rect: CGRect) -> Path {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    var path = Path()
    let steps = 96
    for index in 0...steps {
      let u = Double(index) / Double(steps)
      let angle = start + u * turns * 2 * .pi
      // 少しずつ外へふくらみ、ところどころゆれる。
      let wobble = 0.025 * sin(angle * 2 + 0.7) + 0.015 * sin(angle * 3 + 2.1)
      let r = radius * (0.95 + 0.07 * u + wobble)
      let point = CGPoint(x: center.x + cos(angle) * r * 1.03, y: center.y + sin(angle) * r * 0.97)
      if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
  }
}

/// 紙ふぶき（SwiftUI の Canvas。1秒ちょっとで落ちる）。決まった式で動かすので、同じ時刻なら同じ絵になる。
struct Confetti: View {
  var time: Double
  private static let count = 70
  private static let lifetime = 1.6

  /// 0〜1 のばらつき（添字と種類で決まる）。
  private static func random(_ index: Int, _ kind: Int) -> Double {
    let x = sin(Double(index * 131 + kind * 977)) * 43758.5453
    return x - floor(x)
  }

  var body: some View {
    Canvas { context, size in
      guard time < Self.lifetime else { return }
      for index in 0..<Self.count {
        let delay = Self.random(index, 1) * 0.25
        let local = time - delay
        guard local > 0 else { continue }
        let startX = Self.random(index, 2) * size.width
        let speed = size.height * (0.55 + 0.4 * Self.random(index, 3))
        let x = startX + sin(local * 4 + Self.random(index, 4) * 6) * 24
        let y = -30 + local * speed * 1.1
        let fade = min(1, max(0, (Self.lifetime - time) / 0.5))
        let side = 12 + 10 * Self.random(index, 5)
        var piece = context
        piece.opacity = fade
        piece.translateBy(x: x, y: y)
        piece.rotate(by: .radians(local * (3 + 4 * Self.random(index, 6)) + Self.random(index, 7)))
        let color = Theme.confetti[index % Theme.confetti.count]
        if index % 3 == 0 {
          piece.fill(
            Path(
              ellipseIn: CGRect(x: -side / 2, y: -side / 2, width: side * 0.8, height: side * 0.8)),
            with: .color(color))
        } else {
          piece.fill(
            Path(CGRect(x: -side / 2, y: -side / 4, width: side, height: side / 2)),
            with: .color(color))
        }
      }
    }
    .allowsHitTesting(false)
    .ignoresSafeArea()
  }
}

/// 画の数の点（D152・D218）。枠のない小さな点。書いた画の分だけ色づく。押せる物に見えないよう、紙の縁に小さく置く。
struct StrokeDots: View {
  var total: Int
  var done: Int

  var body: some View {
    HStack(spacing: 10) {
      ForEach(0..<total, id: \.self) { index in
        let filled = index < done
        Circle()
          .fill(filled ? Theme.pink : Theme.inkSoft.opacity(0.3))
          .frame(width: 12, height: 12)
          .scaleEffect(filled ? 1.25 : 1)
          .animation(Motion.pop, value: filled)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(total)かく のうち \(done)かく")
  }
}
