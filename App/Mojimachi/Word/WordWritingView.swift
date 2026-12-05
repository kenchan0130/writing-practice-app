import ContentModel
import JudgeKit
import PracticeKit
import SpriteKit
import SwiftUI

/// ことばを書く画面（試作。D46・D55）。1字ずつ書き、物が下から色づき、書けたら変身する（D43）。
struct WordWritingView: View {
  @State private var model: WordModel
  @State private var transform: TransformScene?
  @State private var transformFinished = false
  /// 変身の場面を作ったときの大きさ。画面の大きさが決まる前に作った場面は、物が枠からはみ出るので、大きさが変わったら作り直す。
  @State private var transformSize: CGSize = .zero
  /// 置いたあとに見せる画面へ行く（服はクローゼット、ほかはまち。D101）。
  var onShowPlaced: (WordKind) -> Void = { _ in }
  /// ことばを選ばせず、決めたことばだけを書く（はじめての流れ。D23）。
  private let locksWord: Bool
  /// 書き終えたあとの「まちを みる」の代わりのボタン（しりとりでは「つぎへ」。D182）。
  /// あれば、変身の終わりを待たずに出す。押すと、物はまちに置いてから `onShowPlaced` を呼ぶ。
  private let finishButton: FinishButton?

  struct FinishButton {
    var title: LocalizedStringKey
    var systemImage: String
  }

  init(
    activity: WritingActivity = WritingActivity(),
    start: String? = nil,
    locksWord: Bool = false,
    choices: [String]? = nil,
    finishButton: FinishButton? = nil,
    onShowPlaced: @escaping (WordKind) -> Void = { _ in }
  ) {
    _model = State(initialValue: WordModel(activity: activity, start: start, choices: choices))
    self.locksWord = locksWord
    self.finishButton = finishButton
    self.onShowPlaced = onShowPlaced
  }

  var body: some View {
    GeometryReader { outer in
      let landscape = outer.size.width > outer.size.height
      Group {
        if landscape {
          // 横向き: 左に、ことばと物と声のボタン。真ん中に書く場所。右にボタン（D210）。
          HStack(alignment: .top, spacing: 24) {
            ScrollView(.vertical, showsIndicators: false) {
              VStack(spacing: 16) {
                letters(size: 56)
                if !model.wordDone { restartButton }
                silhouette(size: 140)
                actions(withPen: true)
              }
              .padding(.top, 116)
            }
            .frame(width: 372)
            VStack(spacing: 12) {
              canvasArea
              dots
            }
            buttons(vertical: true)
          }
        } else {
          // 縦向き: 1段目は「←」と同じ段に、ことば（いまの字が光る）と物。
          // 2段目は声と「みる」。あとは、書く場所をできるだけ大きく（D210）。
          VStack(spacing: 12) {
            HStack(spacing: 12) {
              letters(size: 60)
              // ことば全部に効くので、ことばの字のそばに、控えめな縁だけで置く（D210）。
              if !model.wordDone { restartButton }
              silhouette(size: 104)
            }
            .padding(.leading, WritingCanvasView.backSlot)
            .frame(height: 104)
            HStack(spacing: 12) {
              actions()
              Spacer(minLength: 0)
              PenButton()
            }
            canvasArea
            buttons(vertical: false)
            dots
          }
        }
      }
      .padding(.horizontal, 32)
      .padding(.bottom, 24)
      .padding(.top, 12)
    }
    .defersSystemGestures(on: .all)
    // 字幕は、「←」の段と声の段をおおわないよう、書く場所の上に出す（D210）。ことばが画面に出ているので、同じ字幕は出さない（D216）。
    .overlay { CaptionBubble(onScreen: [model.word], top: 150) }
    .onAppear {
      // ことばを1回だけ言う。あとは、声のボタンを押したときだけ（D209）。
      model.announceWord()
      // はじめての起動の最初のことばの前に、1回だけ選ぶ（D88）。選ぶまで閉じない（D155）。
      if ProgressStore.shared.needsPenColorChoice {
        PopPresenter.shared.show(id: "firstPen") {
          PenColorPicker(title: "ペンの いろを えらぼう") { color in
            ProgressStore.shared.setPenColor(color)
            PopPresenter.shared.dismiss(id: "firstPen")
          }
        }
      }
    }
    .onDisappear { model.stopAll() }
    .onChange(of: model.wordDone) { _, done in
      if !done {
        transform = nil
        transformSize = .zero
        transformFinished = false
      }
    }
  }

  /// 書く場所と、字ごとのごほうび・変身。
  private var canvasArea: some View {
    ZStack {
      GeometryReader { proxy in
        let side =
          min(proxy.size.width, proxy.size.height) * (ProgressStore.shared.largeGrid ? 1 : 0.98)
        canvas
          .frame(width: side, height: side)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .onAppear {
            model.side = side
            #if DEBUG
              if UserDefaults.standard.bool(forKey: "simulateWord") { model.simulateWriting() }
            #endif
          }
          .onChange(of: side) { _, newValue in model.side = newValue }
      }
      if model.wordDone {
        transformView
      }
      if let rating = model.charPraise, !model.wordDone {
        SmallPraise(rating: rating)
      }
    }
  }

  private var dots: some View {
    StrokeDots(
      total: model.currentCharacter?.strokes.count ?? 0, done: model.completedStrokes
    )
    .frame(height: 48)
    .opacity(model.wordDone ? 0 : 1)
  }

  /// 「きく」（ことばをもう一度言う）と「みる」（いまの字の書き順を見せる）。D209・D211。
  private func actions(withPen: Bool = false) -> some View {
    HStack(spacing: 12) {
      SquareActionButton(symbol: "speaker.wave.3.fill", title: "きく", color: Theme.blue) {
        model.announceWord()
      }
      .accessibilityIdentifier("speakButton")
      if !model.wordDone {
        SquareActionButton(symbol: "eye.fill", title: "みる", color: Theme.green) {
          model.watch()
        }
        .accessibilityIdentifier("watchButton")
      }
      if withPen { PenButton() }
    }
  }

  private var restartButton: some View {
    ToolStripButton(title: "ことばを やりなおす", systemImage: "arrow.counterclockwise", outline: true) {
      model.restartWord()
    }
  }

  /// ことばの字。いまの字が光り、書けた字は色でうまる（D55・D210）。
  private func letters(size: CGFloat) -> some View {
    HStack(spacing: 6) {
      ForEach(Array(model.word.enumerated()), id: \.offset) { index, char in
        let done = index < (model.flow?.index ?? 0) || model.wordDone
        let current = index == (model.flow?.index ?? -1) && !model.wordDone
        Text(String(char))
          .font(.learning(size))
          .lineLimit(1)
          .minimumScaleFactor(0.4)
          .foregroundStyle(done ? Color.white : current ? Theme.ink : Theme.inkSoft)
          .frame(maxWidth: 88, minHeight: 88)
          .frame(maxWidth: .infinity)
          .background(
            done ? Theme.pink : current ? Theme.yellow.opacity(0.55) : Color.white.opacity(0.7),
            in: .rect(cornerRadius: 20)
          )
          .overlay {
            if current { RoundedRectangle(cornerRadius: 20).stroke(Theme.accent, lineWidth: 4) }
          }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(model.word)
    .accessibilityIdentifier("wordHeader")
  }

  /// 色づいていく物（D55）。
  private func silhouette(size: CGFloat) -> some View {
    ColoringSilhouette(word: model.word, progress: model.progress)
      .frame(width: size, height: size)
  }

  private var canvas: some View {
    TimelineView(
      .animation(
        paused: model.hintStroke == nil && model.replay == nil && model.watchStart == nil
          && model.flow?.continuationPoint == nil)
    ) { timeline in
      Canvas { context, size in
        CanvasDrawing.guide(in: &context, size: size, letterLines: model.letterLines)
        let scale = size.width / 1000
        if let character = model.currentCharacter, !model.wordDone {
          switch model.mode {
          case .nazoru:
            context.fill(
              CanvasDrawing.outline(character.strokes, scale: scale),
              with: .color(.gray.opacity(0.4)))
          case .usuku:
            context.stroke(
              CanvasDrawing.outline(character.strokes, scale: scale),
              with: .color(.gray.opacity(0.5)), style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
          default:
            break
          }
        }
        for stroke in model.strokes { CanvasDrawing.ink(stroke, in: &context) }
        CanvasDrawing.ink(model.recorder.current, in: &context)
        // 「みる」: どのステップでも、書き順のアニメーションをもう一度見せる（D211）。
        if let start = model.watchStart, let character = model.currentCharacter {
          CanvasDrawing.watch(
            character.strokes, elapsed: timeline.date.timeIntervalSince(start), in: &context,
            scale: scale)
        }
        // 続けてまちがえたときは、お手本の画を1回だけ見せる（D191）。
        if let replay = model.replay, let character = model.currentCharacter, !model.wordDone,
          character.strokes.indices.contains(replay.stroke)
        {
          CanvasDrawing.replay(
            character.strokes[replay.stroke], since: replay.start, now: timeline.date,
            in: &context, scale: size.width / 1000)
        }
        // 書き始めの印（番号）は、書いた線より上に描く。前の画の線で番号が隠れないように。
        if let character = model.currentCharacter, !model.wordDone, model.mode != .jibunde,
          model.watchStart == nil, let flow = model.flow,
          flow.expectedStroke < character.strokes.count
        {
          // 途中で離した線があれば、書き始めではなく、続きの場所を光らせる（D191）。
          if let point = flow.continuationPoint {
            let glow = (sin(timeline.date.timeIntervalSinceReferenceDate * 6) + 1) * 6
            CanvasDrawing.continuationMarker(
              at: point, in: &context, scale: size.width / 1000, pulse: glow)
          } else {
            let pulse =
              model.hintStroke == nil
              ? 0 : (sin(timeline.date.timeIntervalSinceReferenceDate * 6) + 1) * 6
            CanvasDrawing.startMarker(
              for: character.strokes[flow.expectedStroke], number: flow.expectedStroke + 1,
              in: &context, scale: size.width / 1000, pulse: pulse)
          }
        }
      }
    }
    .background(Theme.paper)
    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.paper))
    .overlay(
      RoundedRectangle(cornerRadius: Theme.Radius.paper).stroke(
        Theme.accent.opacity(0.7), lineWidth: 4)
    )
    .softShadow()
    .gesture(StrokeInputGesture { event, convert in model.handle(event, convert: convert) })
    .accessibilityLabel("もじを かく ばしょ")
  }

  /// 変身（SpriteKit。D110）。子どもが書いた字の線を、ことばの字の並びに置いて使う。
  private var transformView: some View {
    GeometryReader { proxy in
      SpriteView(
        scene: scene(for: proxy.size), options: [.allowsTransparency]
      )
      .background(.white.opacity(0.85), in: .rect(cornerRadius: 12))
      .clipShape(.rect(cornerRadius: 12))
    }
  }

  private func scene(for size: CGSize) -> TransformScene {
    if let transform, transformSize == size { return transform }
    let count = max(model.writtenCharacters.count, 1)
    let cell = min(size.width / CGFloat(count), size.height * 0.4)
    let originX = (size.width - cell * CGFloat(count)) / 2
    let side = CGFloat(max(model.side, 1))
    var lines: [[CGPoint]] = []
    var colors: [UIColor] = []
    for (index, strokes) in model.writtenCharacters.enumerated() {
      let left: CGFloat = originX + CGFloat(index) * cell
      let top: CGFloat = size.height * 0.05
      for stroke in strokes {
        let points: [CGPoint] = stroke.map { point in
          let x: CGFloat = left + point.location.x / side * cell
          let y: CGFloat = top + point.location.y / side * cell
          return CGPoint(x: x, y: y)
        }
        lines.append(points)
        colors.append((stroke.first?.color ?? .default).uiColor)
      }
    }
    let image = WordArt.image(word: model.word, size: 600)
    let scene = TransformScene(
      size: size, lines: lines, colors: colors, objectImage: image, kind: model.kind,
      word: model.baseWord, character: ProgressStore.shared.mainCharacter)
    scene.onFinished = { transformFinished = true }
    DispatchQueue.main.async {
      transform = scene
      transformSize = size
    }
    return scene
  }

  /// 書いた物を見に行くボタン（服はクローゼット、いえの物は いえ、ほかは まち。D185）。
  private static func placeTitle(_ kind: WordKind) -> LocalizedStringKey {
    switch kind {
    case .clothes: "クローゼットを みる"
    case .furniture: "いえを みる"
    default: "まちを みる"
    }
  }

  private static func placeSymbol(_ kind: WordKind) -> String {
    switch kind {
    case .clothes: "hanger"
    case .furniture: "sofa.fill"
    default: "house.fill"
    }
  }

  /// いまの字にだけ効くボタンを、書く場所にくっつけて、同じ見た目で並べる（D210）。
  @ViewBuilder
  private func buttons(vertical: Bool) -> some View {
    ToolStrip(vertical: vertical) {
      if model.wordDone {
        if transformFinished || finishButton != nil {
          // 押してほしいのは、これ1つ（色つき）。
          ChildToolButton(
            title: finishButton?.title ?? Self.placeTitle(model.kind),
            systemImage: finishButton?.systemImage ?? Self.placeSymbol(model.kind),
            color: Theme.green
          ) {
            let kind = model.kind
            model.placeInTown()
            onShowPlaced(kind)
          }
        }
        if !locksWord {
          ToolStripButton(title: "もういっこ", systemImage: "arrow.right.circle.fill") {
            model.nextWord()
          }
        }
      } else {
        // 「ひとつ もどす」「ぜんぶ けす」は、いまの字だけ（D154・D191）。
        ToolStripButton(title: "ひとつ もどす", systemImage: "arrow.uturn.backward") {
          model.undo()
        }
        ToolStripButton(title: "ぜんぶ けす", systemImage: "trash") { model.clearLetter() }
        if model.mode == .jibunde {
          ChildToolButton(
            title: "できた！", systemImage: "checkmark.circle.fill", color: Theme.green,
            highlighted: model.highlightsDone
          ) { model.judgeNow() }
        }
      }
    }
    .frame(maxHeight: vertical ? .infinity : nil, alignment: .top)
  }
}

/// 物の影絵が、下から少しずつ色づく（D55）。影絵は絵の透明でない部分から作り、色は絵のもとの色。
private struct ColoringSilhouette: View {
  var word: String
  var progress: Double

  var body: some View {
    let name = WordArt.assetName(for: word)
    Image(name).renderingMode(.template).resizable().scaledToFit()
      .foregroundStyle(.gray.opacity(0.3))
      .overlay {
        GeometryReader { proxy in
          Image(name).renderingMode(.original).resizable().scaledToFit()
            .mask(alignment: .bottom) {
              Rectangle().frame(height: proxy.size.height * progress)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
      }
      .animation(.easeInOut(duration: 0.5), value: progress)
      .accessibilityHidden(true)
  }
}

/// 字が1つ書けたときの小さなごほうび（D152）。ことば全部が書けたときは、変身（D43）に任せる。
private struct SmallPraise: View {
  var rating: Rating
  @State private var appeared = false

  var body: some View {
    VStack(spacing: 8) {
      Circle()
        .stroke(Theme.red, lineWidth: 14)
        .frame(width: 120, height: 120)
      HStack(spacing: 6) {
        ForEach(0..<CelebrationView.stars(rating), id: \.self) { _ in
          Image(systemName: "star.fill").font(.system(size: 30)).foregroundStyle(Theme.yellow)
        }
      }
      Text(CelebrationView.praise(rating)).font(.ui(30, bold: true)).foregroundStyle(Theme.ink)
    }
    .padding(24)
    .background(.white.opacity(0.9), in: .rect(cornerRadius: Theme.Radius.card))
    .softShadow()
    .scaleEffect(appeared ? 1 : 0.5)
    .opacity(appeared ? 1 : 0)
    .onAppear { withAnimation(Motion.pop) { appeared = true } }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
