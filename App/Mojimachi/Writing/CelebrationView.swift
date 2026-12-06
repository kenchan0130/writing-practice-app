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
  /// 余裕のある はなまる: きらきらを足す（評価は変えない。D232）。
  var sparkle = false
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

  var body: some View {
    GeometryReader { proxy in
      let side = min(proxy.size.width, proxy.size.height)
      TimelineView(.animation(paused: reduceMotion || frozenAt != nil)) { timeline in
        let t = reduceMotion ? 10 : (frozenAt ?? timeline.date.timeIntervalSince(started))
        ZStack {
          RedPenMark(rating: rating, t: t, side: side)
          if sparkle { sparkles(t: t, side: side) }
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
      // 点数の星は出さない（どこまで進めたかを赤ペンの まるで見せる。D232）。ことばの小さなごほうびは、星を1つだけ。
      if compact {
        let pop = min(max((t - 0.55) / 0.25, 0), 1)
        Image(systemName: "star.fill")
          .font(.system(size: 38 * unit, weight: .bold))
          .foregroundStyle(Theme.yellow)
          .scaleEffect(0.4 + 0.6 * pop + 0.25 * sin(pop * .pi))
          .opacity(pop)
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

  /// はなまるのまわりに、小さなきらきらが順にまたたく（D232）。
  private func sparkles(t: Double, side: CGFloat) -> some View {
    let spots: [(CGFloat, CGFloat, Double)] = [
      (-0.36, -0.30, 0), (0.38, -0.26, 0.15), (-0.40, 0.22, 0.3), (0.34, 0.34, 0.45),
    ]
    return ZStack {
      ForEach(Array(spots.enumerated()), id: \.offset) { _, spot in
        let phase = min(max((t - 0.9 - spot.2) / 0.3, 0), 1)
        let twinkle = reduceMotion ? 1 : 0.75 + 0.25 * sin(t * 6 + spot.2 * 10)
        Image(systemName: "sparkle")
          .font(.system(size: side * 0.07, weight: .bold))
          .foregroundStyle(Theme.yellow)
          .scaleEffect((0.4 + 0.6 * phase) * twinkle)
          .opacity(phase)
          .offset(x: spot.0 * side, y: spot.1 * side)
      }
    }
    .accessibilityHidden(true)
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

/// にじゅうまるで終えた回に、紙のすみに出す小さな印（紙ふぶき・星・ほめ言葉はなし。D232）。
struct RescueMark: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var started = Date()

  var body: some View {
    TimelineView(.animation(paused: reduceMotion)) { timeline in
      let t = reduceMotion ? 10 : timeline.date.timeIntervalSince(started)
      RedPenMark(rating: .nijumaru, t: t, side: 96)
        .frame(width: 96, height: 96)
    }
    .padding(18)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// 赤ペンで手描きした まる（D218）。ぐるっと描き、書き終わりは少し重なる。
/// はなまるは外にはなびら、にじゅうまるは二重の丸。機械で描いた丸でなく、ゆれのある線。
struct RedPenMark: View {
  var rating: Rating
  var t: Double
  var side: CGFloat

  var body: some View {
    let unit = side
    // 小さな印（石・表の字）は、線を細くして つぶれないようにする（D232）。
    let width = side < 120 ? max(unit * 0.07, 2.5) : max(unit * 0.022, 7)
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
        // 先生の はなまる（D222）: まんなかの ぐるぐるから、そのまま外へ つづけて、つながった はなびらを1周 描く。
        HanamaruStroke(spiral: unit * 0.24, petal: unit * 0.072)
          .trim(from: 0, to: min(max(t / 0.9, 0), 1))
          .stroke(
            Theme.red, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
      }
    }
    .opacity(0.9)
    .frame(width: side, height: side)
    .accessibilityHidden(true)
  }
}

/// はなまる（D222）。学校の先生が赤ペンで描く形を、ひと筆の線にした。
/// 1. まんなかから外へ ぐるぐる（うずまき。2周と少し）。
/// 2. そのまま外へ つづけて、まわりを1周しながら はなびらを描く。はなびらは、外がわが大きな弧で、
///    内がわに小さな くるりが入る、つながった線（中心が円をまわり、その上を小さな円が速くまわる線）。
private nonisolated struct HanamaruStroke: Shape {
  /// うずまきの外の半径。
  var spiral: CGFloat
  /// はなびらの大きさ（小さな円の半径）。
  var petal: CGFloat
  var petals = 9

  func path(in rect: CGRect) -> Path {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    var path = Path()
    let start = -Double.pi / 2
    // 1. うずまき（中から外へ。時計まわり）。
    let turns = 2.2
    let spiralSteps = 160
    var angle = start
    for index in 0...spiralSteps {
      let u = Double(index) / Double(spiralSteps)
      angle = start + u * turns * 2 * .pi
      let wobble = 0.03 * sin(angle * 3 + 1.3)
      let r = spiral * (0.1 + 0.9 * u) * (1 + wobble)
      let point = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
      if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    // 2. はなびら。始まりは うずまきの終わりと同じ所（中心の円の半径 − 小さな円の半径 = うずまきの半径）。
    let ring = spiral + petal
    let count = Double(petals)
    let petalSteps = 64 * petals
    for index in 1...petalSteps {
      let u = Double(index) / Double(petalSteps)
      let phi = angle + u * 2 * .pi
      let psi = angle + .pi + u * 2 * .pi * (count + 1)
      let wobble = 1 + 0.03 * sin(phi * 2 + 0.4)
      let point = CGPoint(
        x: center.x + (cos(phi) * ring + cos(psi) * petal) * wobble,
        y: center.y + (sin(phi) * ring + sin(psi) * petal) * wobble)
      path.addLine(to: point)
    }
    return path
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
