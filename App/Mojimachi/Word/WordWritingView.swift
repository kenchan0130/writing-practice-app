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
  @State private var hop: CGFloat = 0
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
      // 左の列と帯の幅は、画面の幅の割合で決める（D218）。
      let panelWidth = outer.size.width * 0.3
      let stripWidth = max(122, outer.size.width * 0.09)
      Group {
        if landscape {
          // 横向き: 左に、ことばの字・色づく絵・キャラクターときく・かきじゅん。まん中に書く場所。
          // 右に、紙に効く帯。紙の下のまん中に進むボタン（D218）。
          HStack(alignment: .top, spacing: 24) {
            leftColumn(width: panelWidth)
            paperBlock(landscape: true, stripWidth: stripWidth)
          }
        } else {
          // 縦向き: 1段目は「←」と同じ段に、ことばの字（いまの字が光る）と ↺ と絵。
          // 2段目はキャラクターときく・かきじゅん。あとは、書く場所をできるだけ大きく（D218）。
          VStack(spacing: 8) {
            HStack(spacing: 12) {
              letters(size: 56)
              if !model.wordDone { restartButton }
              if !model.wordDone { silhouette(size: 96) }
            }
            .padding(.leading, WritingCanvasView.backSlot)
            .frame(height: 104)
            helperRow(vertical: false, width: outer.size.width - 64)
            paperBlock(landscape: false, stripWidth: stripWidth)
          }
        }
      }
      .padding(.horizontal, 32)
      .padding(.bottom, 24)
      .padding(.top, 12)
    }
    .defersSystemGestures(on: .all)
    // 字幕は、「←」の段と声の段をおおわないよう、書く場所の上に出す（D210）。ことばが画面に出ているので、同じ字幕は出さない（D216）。
    // 声の字幕は、キャラクターの吹き出しに入れる（ここには出さない。D216）。
    .overlay { CaptionBubble(inCharacter: true) }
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

  /// 横向きの左の列: ことばの字（大きく）と ↺ → 色づく絵（大きく）→ キャラクターときく・かきじゅん（D218）。
  private func leftColumn(width: CGFloat) -> some View {
    VStack(spacing: 16) {
      HStack(spacing: 8) {
        letters(size: 56)
        if !model.wordDone { restartButton }
      }
      if !model.wordDone {
        silhouette(size: min(width - 24, 300))
          .frame(maxWidth: .infinity)
      }
      Spacer(minLength: 12)
      helperRow(vertical: true, width: width)
    }
    .frame(width: width)
    // 左上の「←」（ContentView が重ねる）の下から始める（D210）。
    .padding(.top, 116)
  }

  /// キャラクターと、ひとこと・きく・かきじゅん（白地に茶色。D218）。ことばが書けたら、2回跳ねる。
  /// ひとことは、キャラクターの吹き出し1か所（声の字幕も、まちがいの知らせも ここ。D216）。
  /// 場所を決めて取っておくので、言葉が変わってもボタンは動かない。
  private func helperRow(vertical: Bool, width: CGFloat) -> some View {
    Group {
      if vertical {
        // キャラクターと吹き出しを1段に。きく・かきじゅんは、仕切りをはさんで下に離す（D231）。
        VStack(spacing: 20) {
          HStack(spacing: 8) {
            mascot
            bubble(vertical: true, width: width)
          }
          Capsule().fill(Theme.inkSoft.opacity(0.25)).frame(height: 3)
          actions
        }
      } else {
        HStack(spacing: 8) {
          mascot
          bubble(vertical: false, width: width)
          Capsule().fill(Theme.inkSoft.opacity(0.25)).frame(width: 3, height: 80)
            .padding(.horizontal, 12)
          actions
        }
      }
    }
    .onChange(of: model.nudges) { _, _ in hopOnce() }
    .onChange(of: model.wordDone) { _, now in
      guard now, !Motion.reduced else { return }
      Task {
        for height in [-30.0, -18.0] {
          withAnimation(.easeOut(duration: 0.16)) { hop = height }
          try? await Task.sleep(for: .seconds(0.16))
          withAnimation(.easeIn(duration: 0.16)) { hop = 0 }
          try? await Task.sleep(for: .seconds(0.2))
        }
      }
    }
  }

  private var mascot: some View {
    MainCharacterArt(
      character: ProgressStore.shared.mainCharacter, size: 88,
      pose: model.wordDone ? .happy : .normal
    )
    .offset(y: hop)
  }

  /// キャラクターのひとこと。声の字幕が出ているあいだは、字幕の文に入れ替わる。合わなかったときは、やさしいひとこと。
  private var line: String {
    if let caption = VoicePlayer.shared.caption { return caption }
    if model.wordDone { return "じょうずに かけたね！" }
    if let notice = model.notice { return notice }
    if model.missResult != nil { return WritingModel.message(for: .shape) }
    switch model.mode {
    case .nazoru: return "ここから かいてみよう"
    case .usuku: return "おもいだして かいてみよう"
    default: return "じぶんで かいてみよう"
    }
  }

  private func bubble(vertical: Bool, width: CGFloat) -> some View {
    SpeechBubble(
      tail: .left, tailOffset: 0, tilt: 0, popKey: line,
      horizontalPadding: 16, verticalPadding: 10
    ) {
      Text(line).font(.ui(vertical ? 22 : 24, bold: true))
        .lineLimit(3).minimumScaleFactor(0.7)
    }
    .frame(
      maxWidth: .infinity, minHeight: vertical ? 120 : 104, maxHeight: vertical ? 120 : 104,
      alignment: .leading)
  }

  private func hopOnce() {
    guard !Motion.reduced else { return }
    Task {
      withAnimation(.easeOut(duration: 0.16)) { hop = -24 }
      try? await Task.sleep(for: .seconds(0.16))
      withAnimation(.easeIn(duration: 0.16)) { hop = 0 }
    }
  }

  /// 書く場所と、紙の縁の帯、紙の下のまん中の進むボタン。字ごとのごほうび・変身は紙の上に（D218）。
  private func paperBlock(landscape: Bool, stripWidth: CGFloat) -> some View {
    let goHeight: CGFloat = 104
    return GeometryReader { proxy in
      let reserved = landscape ? stripWidth + 12 : 0
      let side =
        min(proxy.size.width - reserved, proxy.size.height - goHeight - 12)
        * (ProgressStore.shared.largeGrid ? 1 : 0.98)
      VStack(spacing: 12) {
        HStack(alignment: .top, spacing: 12) {
          paperArea(side: side)
          if landscape { paperStrip(width: stripWidth).frame(width: stripWidth, alignment: .top) }
        }
        HStack(spacing: 12) {
          Group {
            if landscape {
              goButtons(compact: false)
            } else {
              portraitBar(compact: side < 700)
            }
          }
          .frame(width: side, height: goHeight)
          if landscape { Color.clear.frame(width: stripWidth) }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .onAppear {
        model.side = side
        #if DEBUG
          if UserDefaults.standard.bool(forKey: "simulateWord") { model.simulateWriting() }
        #endif
      }
      .onChange(of: side) { _, newValue in model.side = newValue }
    }
  }

  /// 紙と、字ごとのごほうび・変身（紙と同じ大きさ）。
  private func paperArea(side: CGFloat) -> some View {
    ZStack {
      canvas
        .overlay(alignment: .bottom) {
          StrokeDots(
            total: model.currentCharacter?.strokes.count ?? 0, done: model.completedStrokes
          )
          .padding(.bottom, 16).allowsHitTesting(false)
          .opacity(model.wordDone ? 0 : 1)
        }
        .overlay {
          if let rating = model.charPraise, !model.wordDone {
            PaperCelebration(rating: rating, compact: true)
          }
        }
      if model.wordDone { transformBoard(side: side) }
    }
    .frame(width: side, height: side)
  }

  /// 「きく」（ことばをもう一度言う）と「かきじゅん」（いまの字の書き順を見せる）。D209・D211。
  private var actions: some View {
    HStack(spacing: 12) {
      SquareActionButton(symbol: "speaker.wave.3.fill", title: "きく") {
        model.announceWord()
      }
      .accessibilityIdentifier("speakButton")
      if !model.wordDone {
        SquareActionButton(symbol: "hand.draw.fill", title: "かきじゅん") {
          model.watch()
        }
        .accessibilityIdentifier("watchButton")
      }
    }
  }

  /// ことば全部のやりなおし。ことばの字のそばの、小さな ↺（D218）。
  private var restartButton: some View {
    Button {
      model.restartWord()
    } label: {
      Image(systemName: "arrow.counterclockwise")
        .font(.system(size: 26, weight: .bold))
        .foregroundStyle(Theme.ink)
        .frame(width: 60, height: 60)
        .background(.white, in: .circle)
        .softShadow()
        .frame(width: 104, height: 104)
        .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("ことばを やりなおす")
    .accessibilityIdentifier("restartWord")
  }

  /// 紙の縁の帯（横向き）。ペンが先、そのあとに、いまの字に効く道具。
  private func paperStrip(width: CGFloat) -> some View {
    ToolStrip(vertical: true) {
      PenButton(width: width)
      stripTools(width: width)
    }
  }

  /// 縦向き: 紙の下の段。左に道具、まん中に進むボタン、右にペン。せまいときは、進むボタンを小さくする。
  private func portraitBar(compact: Bool) -> some View {
    HStack(spacing: 12) {
      ToolStrip(vertical: false) { stripTools(width: 104) }
      Spacer(minLength: 0)
      goButtons(compact: compact)
      Spacer(minLength: 0)
      PenButton()
    }
  }

  /// ②③は「やりなおす」だけ、④は「ひとつ もどす」と「ぜんぶ けす」だけ（D154・D191・D218）。
  @ViewBuilder
  private func stripTools(width: CGFloat) -> some View {
    if !model.wordDone {
      if model.mode == .jibunde {
        ToolStripButton(title: "ひとつ もどす", systemImage: "arrow.uturn.backward", width: width) {
          model.undo()
        }
        ToolStripButton(title: "ぜんぶ けす", systemImage: "trash", width: width) {
          model.clearLetter()
        }
      } else {
        ToolStripButton(title: "やりなおす", systemImage: "eraser.fill", width: width) {
          model.clearLetter()
        }
      }
    }
  }

  /// ことばの字。いまの字が光り、書けた字は色でうまる（D55・D210）。
  private func letters(size: CGFloat) -> some View {
    HStack(spacing: 6) {
      ForEach(Array(model.word.enumerated()), id: \.offset) { index, char in
        let done = index < (model.flow?.index ?? 0) || model.wordDone
        let current = index == (model.flow?.index ?? -1) && !model.wordDone
        Text(String(char))
          .learningCentered(size)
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
        // はなまるを重ねているあいだは、次の字のお手本と書き始めの印を まだ出さない（D222）。
        let praising = !model.praisedStrokes.isEmpty
        if let character = model.currentCharacter, !model.wordDone, !praising {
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
        // 字が書けたあと、はなまるを重ねるあいだは、その字を紙に残す（D218）。
        if !model.wordDone {
          for stroke in model.praisedStrokes { CanvasDrawing.ink(stroke, in: &context) }
        }
        CanvasDrawing.ink(model.recorder.current, in: &context)
        // 「かきじゅん」: どのステップでも、書き順のアニメーションをもう一度見せる（D211）。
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
        if let character = model.currentCharacter, !model.wordDone, !praising,
          model.mode != .jibunde, model.watchStart == nil, let flow = model.flow,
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

  /// 変身（SpriteKit。D110）。紙と同じ大きさ・同じ角で、紙の上に重ねる。点線の補助線は隠す（D218）。
  private func transformBoard(side: CGFloat) -> some View {
    SpriteView(scene: scene(for: CGSize(width: side, height: side)), options: [.allowsTransparency])
      .frame(width: side, height: side)
      .background(Theme.paper, in: .rect(cornerRadius: Theme.Radius.paper))
      .clipShape(.rect(cornerRadius: Theme.Radius.paper))
      .overlay(
        RoundedRectangle(cornerRadius: Theme.Radius.paper).stroke(
          Theme.accent.opacity(0.7), lineWidth: 4)
      )
      .softShadow()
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

  /// 書いた物のところへ行く（物は、書けたときに もう置いてある）。
  private func showPlaced() {
    let kind = model.kind
    model.placeInTown()
    onShowPlaced(kind)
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

  /// 紙の下のまん中。色がつくのは「できた！」か、書けたあとの「つぎの ことば」だけ。
  /// 書けた物は、書けたときに もう まちに入っている。「まちを みる」は白地に茶色の、見に行くだけのボタン
  /// （まちへ行かないと物がもらえない形だと、すぐ まちへ行ってしまい、書くのが止まる。D222）。
  /// しりとり（`finishButton`）と、ことばを変えられない画面（`locksWord`）は、色のつくボタンが それぞれの「つぎ」。
  @ViewBuilder
  private func goButtons(compact: Bool) -> some View {
    if model.wordDone {
      HStack(spacing: 16) {
        if let finishButton {
          GoButton(title: finishButton.title, systemImage: finishButton.systemImage, compact: compact) {
            showPlaced()
          }
        } else if transformFinished {
          if locksWord {
            GoButton(
              title: Self.placeTitle(model.kind), systemImage: Self.placeSymbol(model.kind),
              compact: compact
            ) { showPlaced() }
          } else {
            ToolStripButton(
              title: Self.placeTitle(model.kind), systemImage: Self.placeSymbol(model.kind),
              width: compact ? 170 : 200
            ) { showPlaced() }
          }
        }
        if !locksWord {
          GoButton(
            title: "つぎの ことば", systemImage: "arrow.right.circle.fill", compact: compact
          ) { model.nextWord() }
        }
      }
    } else if model.mode == .jibunde {
      GoButton(
        title: "できた！", systemImage: "checkmark.circle.fill", highlighted: model.highlightsDone,
        compact: compact
      ) { model.judgeNow() }
    }
  }
}

/// 物の影絵が、下から少しずつ色づく（D55）。影絵は絵の透明でない部分から作り、色は絵のもとの色。
private struct ColoringSilhouette: View {
  var word: String
  var progress: Double

  var body: some View {
    let name = WordArt.assetName(for: word)
    // りんかくの線を残して、何の絵か分かるようにする（D218）。8方向にずらした同じ形を、茶色で下に敷く。
    ZStack {
      ForEach(0..<8, id: \.self) { index in
        let angle = Double(index) / 8 * 2 * .pi
        Image(name).renderingMode(.template).resizable().scaledToFit()
          .foregroundStyle(Theme.ink.opacity(0.55))
          .offset(x: cos(angle) * 2.5, y: sin(angle) * 2.5)
      }
      Image(name).renderingMode(.template).resizable().scaledToFit()
        .foregroundStyle(Color.white.opacity(0.85))
    }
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
