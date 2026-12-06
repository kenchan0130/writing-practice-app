import ContentModel
import EntitlementKit
import JudgeKit
import PracticeKit
import QuartzCore
import SwiftUI

/// 書く画面（M0 前半の試作。D109）。4ステップ（みる・なぞる・うすく・じぶんで）で練習する（§3.2）。
struct WritingCanvasView: View {
  @State private var model: WritingModel
  @State private var showsLatency = false
  /// 鍵のかかった字を押した（鍵の画面へ。D160）。
  private var onLocked: (Script) -> Void

  /// `onboardingFinish` を渡すと、はじめての流れの最初の1字になる（パネルなし。みる → なぞる だけ。D23・D46）。
  init(
    activity: WritingActivity = WritingActivity(), start: Character? = nil,
    onboardingFinish: (@MainActor () -> Void)? = nil,
    onLocked: @escaping (Script) -> Void = { _ in }
  ) {
    self.onLocked = onLocked
    _model = State(
      initialValue: WritingModel(
        activity: activity, start: start, onboardingFinish: onboardingFinish))
  }

  var body: some View {
    GeometryReader { outer in
      let landscape = outer.size.width > outer.size.height
      // パネルと帯の幅は、画面の幅の割合で決める（13インチでも間が空かない。D218）。
      let panelWidth = outer.size.width * 0.3
      let stripWidth = max(122, outer.size.width * 0.09)
      Group {
        if landscape {
          // 横向き: 書く手と反対の側にパネル（右利きなら左）。D154。
          HStack(alignment: .top, spacing: 24) {
            if panelOnLeft, !model.isOnboarding { sidePanel(vertical: true, width: panelWidth) }
            paperBlock(landscape: true, stripWidth: stripWidth)
            if !panelOnLeft, !model.isOnboarding { sidePanel(vertical: true, width: panelWidth) }
          }
        } else {
          // 縦向き: 1段目は「←」（ContentView が左上に重ねる）の右に、行の表。
          // 2段目はキャラクターとひとこと・きく・みる。あとは、書く場所をできるだけ大きく（D218）。
          VStack(spacing: 8) {
            if !model.isOnboarding {
              sidePanel(vertical: false, width: panelWidth)
                .padding(.leading, Self.backSlot)
                .frame(height: 104)
              WritingHelper(model: model, vertical: false)
              StepPath(model: model, vertical: false)
            } else {
              statusLine
            }
            paperBlock(landscape: false, stripWidth: stripWidth)
          }
        }
      }
      .padding(.horizontal, 32)
      .padding(.bottom, 24)
      .padding(.top, 12)
    }
    .defersSystemGestures(on: .all)
    // 画面に入ったとき字を1回だけ言う。出ていくとき、声と予定の動きを止める（D209）。
    .onAppear { model.announceLetter() }
    .onDisappear { model.stopAll() }
    .overlay(alignment: .topTrailing) {
      // はじめての流れは、段がないので、右上に置く（ふだんは紙の縁の帯。D210）。
      if model.isOnboarding { PenButton().padding(24) }
    }
    // 字幕は、キャラクターの吹き出しに入れる（WritingHelper）。キャラクターのいない、はじめての流れだけ、
    // 書く場所の上に出す（D210・D216）。
    .overlay {
      CaptionBubble(onScreen: [model.guidance], inCharacter: !model.isOnboarding, top: 150)
    }
  }

  /// 「←」の幅（104）とすきま。1段目の行の表は、これだけ右に置く（D210）。
  static let backSlot: CGFloat = 120

  /// 確かめ用: ごほうびの動きを止めて見せる秒数。
  private static var frozenCelebration: Double? {
    #if DEBUG
      UserDefaults.standard.bool(forKey: "freezeCelebration") ? 0.9 : nil
    #else
      nil
    #endif
  }

  /// 帯は、書く手の側（パネルと反対の側）。右ききは右、左ききは左。はじめての流れはパネルがないので右。
  private var toolsOnRight: Bool { panelOnLeft || model.isOnboarding }

  /// パネルは書く手と反対の側に置く（D154）。右利きなら左。
  private var panelOnLeft: Bool {
    ProgressStore.shared.currentProfile?.handedness != .left
  }

  private func sidePanel(vertical: Bool, width: CGFloat) -> some View {
    WritingPanel(model: model, vertical: vertical, width: width) {
      onLocked(model.script.entitlementScript)
    }
  }

  /// 書く場所と、紙の縁の帯（紙に効く）、紙の下のまん中の進むボタン（D218）。
  /// 横向きは帯を紙の横に縦に、縦向きは紙の下の段の両端に置く（進むボタンは、まん中）。
  private func paperBlock(landscape: Bool, stripWidth: CGFloat) -> some View {
    let goHeight: CGFloat = 104
    return VStack(spacing: 12) {
      if landscape, model.isOnboarding { statusLine }
      GeometryReader { proxy in
        let reserved = landscape ? stripWidth + 12 : 0
        let below = goHeight + 12
        let side =
          min(proxy.size.width - reserved, proxy.size.height - below)
          * (ProgressStore.shared.largeGrid ? 1 : 0.98)
        VStack(spacing: 12) {
          HStack(alignment: .top, spacing: 12) {
            if landscape, !toolsOnRight { paperStrip(vertical: true, width: stripWidth) }
            paper.frame(width: side, height: side)
            if landscape, toolsOnRight { paperStrip(vertical: true, width: stripWidth) }
          }
          // 紙の下のまん中。縦向きは、両端に帯（左: 道具・右: ペン）。
          HStack(spacing: 12) {
            if landscape, !toolsOnRight { Color.clear.frame(width: stripWidth) }
            Group {
              if landscape {
                goButton(compact: false)
              } else {
                portraitBar(width: side)
              }
            }
            .frame(width: side, height: goHeight)
            if landscape, toolsOnRight { Color.clear.frame(width: stripWidth) }
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
          model.side = side
          #if DEBUG
            if let until = UserDefaults.standard.string(forKey: "simulateUntil") {
              model.simulateModelWriting(until: PracticeStep(rawValue: until))
            } else if UserDefaults.standard.bool(forKey: "simulateWriting") {
              model.simulateModelWriting()
            }
          #endif
        }
        .onChange(of: side) { _, newValue in model.side = newValue }
      }
      #if DEBUG
        if UserDefaults.standard.bool(forKey: "debugControls") { debugControls }
      #endif
    }
  }

  /// 紙の縁の帯（横向き。縦に並べる）。ペンが先（いつも同じ場所）、そのあとに、いまの段階の道具。
  private func paperStrip(vertical: Bool, width: CGFloat) -> some View {
    ToolStrip(vertical: vertical) {
      if !model.isOnboarding { PenButton(width: width) }
      stripTools(width: width)
    }
    .frame(width: width, alignment: .top)
  }

  /// 縦向き: 紙の下の段。左に道具、まん中に進むボタン、右にペン。せまいときは、進むボタンを小さくする。
  private func portraitBar(width: CGFloat) -> some View {
    HStack(spacing: 12) {
      ToolStrip(vertical: false) { stripTools(width: 104) }
      Spacer(minLength: 0)
      goButton(compact: width < 700)
      Spacer(minLength: 0)
      if !model.isOnboarding { PenButton() }
    }
  }

  /// 紙に効く道具。②③は「やりなおす」だけ、④は「ひとつ もどす」と「ぜんぶ けす」だけ。
  /// 書けたあとは「もういっかい」。どれも白地に茶色（色は進むボタンだけ。D218）。
  @ViewBuilder
  private func stripTools(width: CGFloat) -> some View {
    if model.isOnboarding {
      if model.finishedRating == nil {
        ToolStripButton(title: "やりなおす", systemImage: "eraser.fill", width: width) {
          model.retryStep()
        }
        .simultaneousGesture(TapGesture().onEnded { model.cancelAutoAdvance() })
      }
    } else if model.finishedRating != nil {
      ToolStripButton(
        title: "もういっかい", systemImage: "arrow.counterclockwise", width: max(width, 122)
      ) {
        model.restartCharacter()
      }
    } else if model.step == .nazoru || model.step == .usuku {
      ToolStripButton(title: "やりなおす", systemImage: "eraser.fill", width: width) {
        model.retryStep()
      }
    } else if model.step == .jibunde {
      ToolStripButton(title: "ひとつ もどす", systemImage: "arrow.uturn.backward", width: width) {
        model.undo()
      }
      ToolStripButton(title: "ぜんぶ けす", systemImage: "trash", width: width) { model.clear() }
    }
  }

  /// 進むボタン。色がつくのは、これだけ（D218）。書けたあとは「つぎの もじ」がふわふわ動いて待つ。
  @ViewBuilder
  private func goButton(compact: Bool) -> some View {
    if model.isOnboarding {
      EmptyView()
    } else if model.finishedRating != nil {
      GoButton(
        title: "つぎの もじ", systemImage: "arrow.right.circle.fill", bobbing: true, compact: compact
      ) {
        model.nextCharacter()
      }
    } else if model.step == .jibunde {
      GoButton(
        title: "できた！", systemImage: "checkmark.circle.fill", highlighted: model.highlightsDone,
        compact: compact
      ) { model.judgeNow() }
    }
  }

  #if DEBUG
    private var debugControls: some View {
      HStack(spacing: 24) {
        Picker("判定", selection: $model.preset) {
          Text("はじめて").tag(JudgePreset.hajimete)
          Text("なれてきた").tag(JudgePreset.naretekita)
          Text("しっかり").tag(JudgePreset.shikkari)
          Text("きっちり").tag(JudgePreset.kicchiri)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        Text(model.step.map(stepName) ?? "").foregroundStyle(.secondary)
        Toggle("遅れの目安", isOn: $showsLatency).fixedSize()
      }
      // 左上の「←」と、ペンのボタンと重ならないように、両側をあける。
      .padding(.horizontal, 140)
    }
  #endif

  /// はじめての流れ用の一言（案内役のひとこと。パネルを出さないかわり）。
  private var statusLine: some View {
    Text(model.guidance)
      .font(.ui(32, bold: true))
      .foregroundStyle(Theme.ink)
      .frame(maxWidth: .infinity, minHeight: 64)
      .accessibilityIdentifier("onboardingGuidance")
  }

  /// 判定の細かい中身（開発用。起動の引数 `-judgeDetail YES` のときだけ。D218）。
  @ViewBuilder
  private var judgeDetail: some View {
    #if DEBUG
      if UserDefaults.standard.bool(forKey: "judgeDetail"), let result = model.result,
        !result.issues.isEmpty
      {
        Text(result.issues.map(describe).joined(separator: " / "))
          .font(.caption).foregroundStyle(.secondary)
          .padding(6)
          .allowsHitTesting(false)
      }
    #endif
  }

  #if DEBUG
    private func describe(_ issue: JudgeIssue) -> String {
      switch issue {
      case .strokeCount(let expected, let actual): "画数 \(actual)/\(expected)"
      case .order(let written, let model): "書き順 \(written + 1)→\(model + 1)"
      case .direction(let model): "\(model + 1)画目の向き"
      case .mirrored: "鏡の字"
      case .shape(let model, let distance): "\(model + 1)画目の形 \(Int(distance))"
      case .deviation(let model, let distance): "\(model + 1)画目のずれ \(Int(distance))"
      }
    }
  #endif

  /// 紙。ごほうびと画の点は、紙の上に重ねる（D218）。
  private var paper: some View {
    canvas
      .overlay(alignment: .bottom) {
        // 画の点は、枠のない小さな点で、紙の下の縁に。
        if !model.isOnboarding {
          StrokeDots(total: model.strokeTotal, done: model.strokesDone)
            .padding(.bottom, 16).allowsHitTesting(false)
        }
      }
      .overlay(alignment: .topLeading) { judgeDetail }
      .overlay {
        if model.showsCelebration, let rating = model.finishedRating {
          PaperCelebration(
            rating: rating, apples: model.appleCount, sparkle: model.sparkle,
            frozenAt: Self.frozenCelebration
          )
          .accessibilityIdentifier("celebration")
        }
      }
      .overlay(alignment: .topTrailing) {
        // にじゅうまるで終えた回は、紙に小さな にじゅうまるの印だけを出す（紙ふぶきなし。D232）。
        if model.rescued, model.finishedRating == .nijumaru {
          RescueMark()
            .accessibilityIdentifier("rescueMark")
        }
      }
      .overlay {
        // はじめての流れだけ、紙をさわると次へ進める（ふだんは「つぎの もじ」で進む）。
        if model.isOnboarding, model.showsCelebration {
          Color.clear.contentShape(.rect).onTapGesture { model.dismissCelebration() }
        }
      }
      .animation(Motion.gentle, value: model.showsCelebration)
  }

  private var canvas: some View {
    TimelineView(
      .animation(
        paused: model.step != .miru && model.hintStroke == nil && model.replay == nil
          && model.watchStart == nil && model.flow?.continuationPoint == nil)
    ) { timeline in
      Canvas { context, size in
        CanvasDrawing.guide(in: &context, size: size, letterLines: model.letterLines)
        if let character = model.character {
          drawStep(character, in: &context, size: size, now: timeline.date)
        }
        drawWriting(in: &context, size: size)
        // 「みる」: どのステップでも、書き順のアニメーションをもう一度見せる（D211）。
        if let start = model.watchStart, let character = model.character {
          CanvasDrawing.watch(
            character.strokes, elapsed: timeline.date.timeIntervalSince(start), in: &context,
            scale: size.width / 1000)
        }
        // 続けてまちがえたときは、お手本の画を1回だけ見せる（D191）。
        if let replay = model.replay, let character = model.character,
          character.strokes.indices.contains(replay.stroke)
        {
          CanvasDrawing.replay(
            character.strokes[replay.stroke], since: replay.start, now: timeline.date,
            in: &context, scale: size.width / 1000)
        }
        // 書き始めの印（番号）は、書いた線より上に描く。前の画の線で番号が隠れないように。
        if let character = model.character {
          drawMarker(character, in: &context, size: size, now: timeline.date)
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

  /// 子どもが書いた線。
  private func drawWriting(in context: inout GraphicsContext, size: CGSize) {
    for (index, stroke) in model.strokes.enumerated() {
      if model.wrongFeedback?.writtenStroke == index, model.finishedRating == nil {
        // ちがった画は、やさしい色で目立たせる（D195。赤やバツは使わない）。
        CanvasDrawing.ink(stroke, in: &context, color: Color(red: 0.98, green: 0.62, blue: 0.2))
      } else {
        CanvasDrawing.ink(stroke, in: &context)
      }
    }
    CanvasDrawing.ink(model.recorder.current, in: &context)
    if let last = model.recorder.current.last {
      CanvasDrawing.ink([last] + model.recorder.predicted, in: &context, opacity: 0.5)
    }
    if showsLatency, model.recorder.lastInputTime > 0 {
      let delay = (CACurrentMediaTime() - model.recorder.lastInputTime) * 1000
      context.draw(
        Text(String(format: "入力から描画まで %.1f ms", delay)).font(.caption).foregroundStyle(.gray),
        at: CGPoint(x: size.width - 110, y: 16))
    }
  }

  /// ステップごとのお手本（§3.2）。
  private func drawStep(
    _ character: CharacterData, in context: inout GraphicsContext, size: CGSize, now: Date
  ) {
    let scale = size.width / 1000
    switch model.step {
    case .miru:
      // ① みる: お手本を薄く出し、書き順のとおりに1画ずつ線を引いていく。
      let elapsed = model.animationStart.map { now.timeIntervalSince($0) } ?? 0
      CanvasDrawing.watch(character.strokes, elapsed: elapsed, in: &context, scale: scale)
    case .nazoru:
      // ② なぞる: 太いお手本と、書き始めの印（●）。
      context.fill(
        CanvasDrawing.outline(character.strokes, scale: scale), with: .color(.gray.opacity(0.4)))
    case .usuku:
      // ③ うすく: お手本を点線だけで。
      context.stroke(
        CanvasDrawing.outline(character.strokes, scale: scale), with: .color(.gray.opacity(0.5)),
        style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
    case .jibunde:
      // ④ じぶんで: 何も出さない。判定のあとはお手本を重ねる（§3.2）。
      if model.result != nil {
        context.fill(
          CanvasDrawing.outline(character.strokes, scale: scale), with: .color(.gray.opacity(0.22)))
      }
      // 終わり方のヒント: その画の終わりに印をつける（D145）。
      if let hint = model.endingHint, character.strokes.indices.contains(hint.stroke),
        let end = character.strokes[hint.stroke].centerlinePoints().last
      {
        context.stroke(
          CanvasDrawing.dot(at: end, scale: scale, radius: 28), with: .color(.orange),
          style: StrokeStyle(lineWidth: 5, dash: [6, 5]))
      }
    case nil:
      break
    }
  }

  /// 書き始めの印を出すステップだけ描く（② なぞる はいつも、③ うすく はヒントのときだけ）。
  private func drawMarker(
    _ character: CharacterData, in context: inout GraphicsContext, size: CGSize, now: Date
  ) {
    let scale = size.width / 1000
    guard model.watchStart == nil else { return }
    switch model.step {
    case .nazoru:
      drawStartMarker(character, in: &context, scale: scale, now: now)
    // ③ は、はじめて のときはいつも、次に書く画の書き始めと向きを出す（D211）。ほかは、まちがえたときだけ。
    case .usuku where model.hintStroke != nil || model.preset == .hajimete:
      drawStartMarker(character, in: &context, scale: scale, now: now)
    default:
      break
    }
  }

  /// 次に書く画の書き始めの印。違う画を書いたあとは、光らせる（D47）。
  private func drawStartMarker(
    _ character: CharacterData, in context: inout GraphicsContext, scale: Double, now: Date
  ) {
    guard let flow = model.flow, flow.expectedStroke < character.strokes.count else { return }
    // 途中で離した線があれば、書き始めではなく、続きの場所を光らせる（D191）。
    if let point = flow.continuationPoint {
      let glow = (sin(now.timeIntervalSinceReferenceDate * 6) + 1) * 6
      CanvasDrawing.continuationMarker(at: point, in: &context, scale: scale, pulse: glow)
      return
    }
    let pulse = model.hintStroke == nil ? 0 : (sin(now.timeIntervalSinceReferenceDate * 6) + 1) * 6
    CanvasDrawing.startMarker(
      for: character.strokes[flow.expectedStroke], number: flow.expectedStroke + 1, in: &context,
      scale: scale, pulse: pulse)
  }

  private func stepName(_ step: PracticeStep) -> String {
    switch step {
    case .miru: String(localized: "① みる")
    case .nazoru: String(localized: "② なぞる")
    case .usuku: String(localized: "③ うすく")
    case .jibunde: String(localized: "④ じぶんで")
    }
  }

}

#Preview {
  WritingCanvasView()
}
