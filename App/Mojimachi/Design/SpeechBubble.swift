import SwiftUI

/// 吹き出しの形（D216）。本体としっぽを1本の線でつなぎ、しっぽは曲線で本体に溶けこむ。
/// 線は、キャラクターの絵と同じこげ茶。
nonisolated struct SpeechBubbleShape: Shape {
  enum Tail: Sendable { case down, up, left, right }

  var tail: Tail = .down
  /// しっぽの根元を、辺の真ん中からずらす量（下・上のしっぽは右へ、左・右のしっぽは下へ、プラス）。
  var offset: CGFloat = 0
  var radius: CGFloat = 48
  /// しっぽの長さ（本体の外へ出る分）と、根元の幅。
  var tailLength: CGFloat = 28
  var tailWidth: CGFloat = 40

  var animatableData: CGFloat {
    get { offset }
    set { offset = newValue }
  }

  func path(in rect: CGRect) -> Path {
    // しっぽが下向きの形を作って、向きに合わせて回す。
    let vertical = tail == .down || tail == .up
    let width = vertical ? rect.width : rect.height
    let height = vertical ? rect.height : rect.width
    let local = downPath(width: width, height: height)
    let transform: CGAffineTransform
    switch tail {
    case .down: transform = .identity
    case .up:
      transform = CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: rect.width, ty: rect.height)
    case .left: transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: rect.width, ty: 0)
    case .right: transform = CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: rect.height)
    }
    return local.applying(transform).offsetBy(dx: rect.minX, dy: rect.minY)
  }

  /// しっぽが下の向き。左上が原点で、幅 `width`・高さ `height`（しっぽを含む）。
  private func downPath(width w: CGFloat, height h: CGFloat) -> Path {
    let bodyHeight = max(h - tailLength, 1)
    var r = min(radius, bodyHeight / 2, w / 2)
    // 細長い吹き出し（1行の丸薬形）は、辺がほとんど平らでなく、しっぽの根元が角にかかって
    // 線がねじれる。しっぽの根元の分だけ辺を平らに残し、足りなければ角を少し小さくする（D218）。
    let wanted = tailWidth + 8
    if w - 2 * r < wanted { r = max(min(r, (w - wanted) / 2), min(r, 16)) }
    let half = min(tailWidth / 2, max((w - 2 * r) / 2 - 2, 4))
    // 回したときに、プラスの向きが同じになるようにそろえる。
    let signed = (tail == .down || tail == .left) ? offset : -offset
    let low = r + half + 4
    let high = w - r - half - 4
    // 細い吹き出し（丸い角で辺がほとんど平らでない）は、しっぽを真ん中に。
    let cx = low <= high ? min(max(w / 2 + signed, low), high) : w / 2
    var p = Path()
    p.move(to: CGPoint(x: r, y: 0))
    p.addLine(to: CGPoint(x: w - r, y: 0))
    p.addArc(
      center: CGPoint(x: w - r, y: r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(0),
      clockwise: false)
    p.addLine(to: CGPoint(x: w, y: bodyHeight - r))
    p.addArc(
      center: CGPoint(x: w - r, y: bodyHeight - r), radius: r, startAngle: .degrees(0),
      endAngle: .degrees(90), clockwise: false)
    // しっぽ（右の根元 → 先 → 左の根元。先は少し右へ曲がる）。
    p.addLine(to: CGPoint(x: cx + half, y: bodyHeight))
    let tip = CGPoint(x: cx + half * 0.35, y: h)
    p.addCurve(
      to: tip,
      control1: CGPoint(x: cx + half * 0.55, y: bodyHeight + tailLength * 0.35),
      control2: CGPoint(x: cx + half * 0.8, y: h - tailLength * 0.2))
    p.addCurve(
      to: CGPoint(x: cx - half, y: bodyHeight),
      control1: CGPoint(x: cx - half * 0.35, y: h - tailLength * 0.1),
      control2: CGPoint(x: cx - half * 0.7, y: bodyHeight + tailLength * 0.3))
    p.addLine(to: CGPoint(x: r, y: bodyHeight))
    p.addArc(
      center: CGPoint(x: r, y: bodyHeight - r), radius: r, startAngle: .degrees(90),
      endAngle: .degrees(180), clockwise: false)
    p.addLine(to: CGPoint(x: 0, y: r))
    p.addArc(
      center: CGPoint(x: r, y: r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270),
      clockwise: false)
    p.closeSubpath()
    return p
  }
}

/// 吹き出し（D216）。ホームのひとこと・書く画面のキャラクター・しりとり・あいさつ・声の字幕は、これを使う。
/// 白い地に、こげ茶の細い線（3pt）。影はとてもうすい。出るときと、言葉が変わるときは、
/// しっぽの根元からぽんとふくらむ。
struct SpeechBubble<Content: View>: View {
  var tail: SpeechBubbleShape.Tail = .down
  var tailOffset: CGFloat = 0
  /// ほんの少しかたむける（角度）。
  var tilt: Double = 0
  /// この値が変わったら、もう一度ぽんと出す（言葉が変わったとき）。
  var popKey: String = ""
  var horizontalPadding: CGFloat = 28
  var verticalPadding: CGFloat = 18
  @ViewBuilder var content: () -> Content

  @State private var scale: CGFloat = 0.6
  @State private var size = CGSize(width: 200, height: 100)

  private let tailLength: CGFloat = 28

  var body: some View {
    content()
      .font(.ui(32, bold: true))
      .foregroundStyle(Theme.ink)
      .multilineTextAlignment(.center)
      .padding(.horizontal, horizontalPadding)
      .padding(.vertical, verticalPadding)
      .padding(tailEdge, tailLength)
      .background {
        let shape = SpeechBubbleShape(
          tail: tail, offset: tailOffset, radius: Theme.Radius.large, tailLength: tailLength)
        ZStack {
          shape.fill(.white)
          shape.stroke(
            Theme.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .shadow(color: Theme.ink.opacity(0.08), radius: 6, y: 3)
      }
      .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
      .rotationEffect(.degrees(tilt))
      .scaleEffect(scale, anchor: anchor)
      .opacity(scale < 0.7 ? 0 : 1)
      .onAppear { pop(from: 0.6) }
      .onChange(of: popKey) { pop(from: 0.88) }
  }

  private var tailEdge: Edge.Set {
    switch tail {
    case .down: .bottom
    case .up: .top
    case .left: .leading
    case .right: .trailing
    }
  }

  /// ふくらむ中心（しっぽの先の近く）。
  private var anchor: UnitPoint {
    let w = max(size.width, 1)
    let h = max(size.height, 1)
    switch tail {
    case .down: return UnitPoint(x: min(max(0.5 + tailOffset / w, 0.1), 0.9), y: 1)
    case .up: return UnitPoint(x: min(max(0.5 + tailOffset / w, 0.1), 0.9), y: 0)
    case .left: return UnitPoint(x: 0, y: min(max(0.5 + tailOffset / h, 0.1), 0.9))
    case .right: return UnitPoint(x: 1, y: min(max(0.5 + tailOffset / h, 0.1), 0.9))
    }
  }

  private func pop(from start: CGFloat) {
    scale = start
    withAnimation(Motion.pop) { scale = 1 }
  }
}

extension SpeechBubble where Content == Text {
  /// 文字だけの吹き出し。
  init(
    _ text: String, tail: SpeechBubbleShape.Tail = .down, tailOffset: CGFloat = 0,
    tilt: Double = 0, size: CGFloat = 32
  ) {
    self.init(tail: tail, tailOffset: tailOffset, tilt: tilt, popKey: text) {
      Text(text).font(.ui(size, bold: true))
    }
  }
}
