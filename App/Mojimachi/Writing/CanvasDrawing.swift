import ContentModel
import JudgeKit
import SwiftUI

/// 続けてまちがえたときに、お手本の1画を1回だけ動かして見せる（D191）。
struct ModelReplay: Equatable {
  var stroke: Int
  var start: Date
  /// 線を引き終えるまでの秒数。
  static let duration = 1.2
}

/// 書く場所に描くものの共通の部品（マス、お手本、書いた線）。
enum CanvasDrawing {
  /// いまの子のペンの色（D88）。
  static var inkColor: Color { ProgressStore.shared.penColor.color }

  /// マスと十字の補助線（十字だけ。罫線は引かない。D152）。
  /// `letterLines`（マス 0〜1000 の高さ4つ）を渡すと、十字の代わりに英語の4本の線を引く（D180）。
  /// 基本の線（下から2本目）だけ、濃い実線にする。
  static func guide(
    in context: inout GraphicsContext, size: CGSize, letterLines: [Double]? = nil
  ) {
    if let letterLines {
      let scale = size.height / 1000
      for (index, y) in letterLines.enumerated() {
        var line = Path()
        line.move(to: CGPoint(x: 0, y: y * scale))
        line.addLine(to: CGPoint(x: size.width, y: y * scale))
        let isBase = index == 2
        context.stroke(
          line, with: .color(isBase ? Theme.pink.opacity(0.6) : Theme.accent.opacity(0.4)),
          style: isBase
            ? StrokeStyle(lineWidth: 3) : StrokeStyle(lineWidth: 2, dash: [10, 8]))
      }
    } else {
      var cross = Path()
      cross.move(to: CGPoint(x: size.width / 2, y: 0))
      cross.addLine(to: CGPoint(x: size.width / 2, y: size.height))
      cross.move(to: CGPoint(x: 0, y: size.height / 2))
      cross.addLine(to: CGPoint(x: size.width, y: size.height / 2))
      context.stroke(
        cross, with: .color(Theme.accent.opacity(0.4)),
        style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
    }
    context.stroke(
      Path(CGRect(origin: .zero, size: size)), with: .color(Theme.accent.opacity(0.7)),
      lineWidth: 4)
  }

  /// お手本の字（かなは Klee One の形の輪郭、アルファベットと数字は中心線を太らせた輪郭。D55・D106・D180）。
  static func outline(_ strokes: [CharacterData.Stroke], scale: Double) -> Path {
    var path = Path()
    for stroke in strokes {
      for sub in stroke.outline ?? [] where sub.start.count == 2 {
        path.move(to: CGPoint(x: sub.start[0] * scale, y: sub.start[1] * scale))
        for s in sub.segments where s.count == 6 {
          path.addCurve(
            to: CGPoint(x: s[4] * scale, y: s[5] * scale),
            control1: CGPoint(x: s[0] * scale, y: s[1] * scale),
            control2: CGPoint(x: s[2] * scale, y: s[3] * scale))
        }
        path.closeSubpath()
      }
    }
    return path
  }

  /// 途中で離した線の続きを書く場所の印（光る丸と「ここから つづき」。D191）。
  static func continuationMarker(
    at p: JudgeKit.Point, in context: inout GraphicsContext, scale: Double, pulse: Double
  ) {
    let center = CGPoint(x: p.x * scale, y: p.y * scale)
    let radius = 22 + pulse
    context.fill(
      Path(
        ellipseIn: CGRect(
          x: center.x - radius - 4, y: center.y - radius - 4, width: (radius + 4) * 2,
          height: (radius + 4) * 2)), with: .color(.white.opacity(0.9)))
    context.fill(
      Path(
        ellipseIn: CGRect(
          x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
      with: .color(Theme.pink))
    context.draw(
      Text("ここから つづき").font(.ui(22, bold: true)).foregroundStyle(Theme.ink),
      at: CGPoint(x: center.x, y: center.y - radius - 22))
  }

  /// お手本の1画を、書き始めから少しずつ引いていく（D191）。
  static func replay(
    _ stroke: CharacterData.Stroke, since start: Date, now: Date,
    in context: inout GraphicsContext, scale: Double
  ) {
    let progress = min(max(now.timeIntervalSince(start) / ModelReplay.duration, 0), 1)
    let points = stroke.centerlinePoints()
    guard progress > 0, points.count > 1 else { return }
    let shown = points.prefix(max(2, Int(Double(points.count) * progress)))
    var path = Path()
    path.addLines(shown.map { CGPoint(x: $0.x * scale, y: $0.y * scale) })
    context.stroke(
      path, with: .color(Color(red: 0.9, green: 0.35, blue: 0.2)),
      style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
    if progress < 1, let tip = shown.last {
      context.fill(dot(at: tip, scale: scale, radius: 16), with: .color(.orange))
    }
  }

  /// 「かきじゅん」の書き順のアニメーション（D211）。`elapsed` は始めてからの秒数。
  /// ① と、どのステップでも押せる「かきじゅん」ボタンで共通。
  static func watch(
    _ strokes: [CharacterData.Stroke], elapsed: Double, in context: inout GraphicsContext,
    scale: Double
  ) {
    context.fill(outline(strokes, scale: scale), with: .color(.gray.opacity(0.18)))
    let per = watchDuration + watchGap
    for (i, stroke) in strokes.enumerated() {
      let progress = min(max((elapsed - Double(i) * per) / watchDuration, 0), 1)
      guard progress > 0 else { break }
      let points = stroke.centerlinePoints()
      let shown = points.prefix(max(2, Int(Double(points.count) * progress)))
      var path = Path()
      path.addLines(shown.map { CGPoint(x: $0.x * scale, y: $0.y * scale) })
      context.stroke(
        path, with: .color(Color(red: 0.9, green: 0.35, blue: 0.2)),
        style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
      if progress < 1, let tip = shown.last {
        context.fill(dot(at: tip, scale: scale, radius: 16), with: .color(.orange))
      }
    }
  }

  /// 1画を描く秒数と、画のあいだの秒数（保護者用の画面の「お手本の速さ」で変わる）。
  static var watchDuration: Double { 0.9 * ProgressStore.shared.modelSpeed.factor }
  static let watchGap = 0.3

  /// 「かきじゅん」の全体の秒数。
  static func watchTotal(strokeCount: Int) -> Double {
    Double(strokeCount) * (watchDuration + watchGap)
  }

  static func dot(at p: JudgeKit.Point, scale: Double, radius: Double) -> Path {
    Path(
      ellipseIn: CGRect(
        x: p.x * scale - radius, y: p.y * scale - radius, width: radius * 2, height: radius * 2))
  }

  /// 次に書く画の書き始めの印（ピンクの丸に何画目かの番号。D152）と、向きを示す矢印（②。D47）。
  /// `pulse` で光らせる。`number` は 1 から。
  static func startMarker(
    for stroke: CharacterData.Stroke, number: Int, in context: inout GraphicsContext,
    scale: Double, pulse: Double
  ) {
    let points = stroke.centerlinePoints()
    guard let start = points.first else { return }
    let pink = Theme.pink
    if points.count > 6 {
      var arrow = Path()
      arrow.addLines(points.prefix(7).map { CGPoint(x: $0.x * scale, y: $0.y * scale) })
      context.stroke(
        arrow, with: .color(pink.opacity(0.75)),
        style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [2, 8]))
      // 向きを示す矢じり（D211）。書き始めから少し進んだ所に、進む向きで置く。
      let tip = points[6]
      let from = points[3]
      let angle = atan2((tip.y - from.y), (tip.x - from.x))
      let size = 22.0
      var head = Path()
      for side in [-1.0, 1.0] {
        head.move(to: CGPoint(x: tip.x * scale, y: tip.y * scale))
        head.addLine(
          to: CGPoint(
            x: tip.x * scale - size * cos(angle + side * 0.5),
            y: tip.y * scale - size * sin(angle + side * 0.5)))
      }
      context.stroke(
        head, with: .color(pink),
        style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
    }
    // 丸の大きさは画面の大きさ（ポイント）で決める。
    let center = CGPoint(x: start.x * scale, y: start.y * scale)
    let radius = 24 + pulse
    context.fill(
      Path(
        ellipseIn: CGRect(
          x: center.x - radius - 4, y: center.y - radius - 4, width: (radius + 4) * 2,
          height: (radius + 4) * 2)), with: .color(.white.opacity(0.9)))
    context.fill(
      Path(
        ellipseIn: CGRect(
          x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
      with: .color(pink))
    context.draw(
      Text("\(number)").font(.ui(26, bold: true)).foregroundStyle(.white), at: center)
  }

  /// 太さが変わる線を、点どうしをつなぐ短い線で描く。
  static func ink(
    _ points: [DrawnPoint], in context: inout GraphicsContext, color: Color? = nil,
    opacity: Double = 1
  ) {
    // 色は、書いたときに線へ付けた色（D88）。
    let color = (color ?? points.first?.color.color ?? inkColor).opacity(opacity)
    if points.count == 1, let point = points.first {
      let r = point.width / 2
      context.fill(
        Path(
          ellipseIn: CGRect(
            x: point.location.x - r, y: point.location.y - r, width: r * 2, height: r * 2)),
        with: .color(color))
      return
    }
    for (a, b) in zip(points, points.dropFirst()) {
      var segment = Path()
      segment.move(to: a.location)
      segment.addLine(to: b.location)
      context.stroke(
        segment, with: .color(color),
        style: StrokeStyle(lineWidth: (a.width + b.width) / 2, lineCap: .round, lineJoin: .round))
    }
  }
}
