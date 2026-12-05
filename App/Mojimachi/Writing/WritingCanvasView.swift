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
      Group {
        if landscape {
          // 横向き: 書く手と反対の側にパネル（右利きなら左）。D154。
          HStack(alignment: .top, spacing: 24) {
            if panelOnLeft, !model.isOnboarding { sidePanel(vertical: true) }
            // 道具は、書く場所の横にくっつけて縦に並べる。パネルと反対の側（書く手の側）。
            // 左ききは左側になるので、「←」の下から始める（D210）。
            if !toolsOnRight { toolBar(vertical: true).padding(.top, 116) }
            mainColumn(landscape: true)
            if toolsOnRight { toolBar(vertical: true) }
            if !panelOnLeft, !model.isOnboarding { sidePanel(vertical: true) }
          }
        } else {
          // 縦向き: 横に置くと書く場所が狭くなるので、上に置く。
          // 1段目は「←」（ContentView が左上に重ねる）と同じ段に、字の矢印と小さな表を並べる（D210）。
          VStack(spacing: 12) {
            if !model.isOnboarding {
              sidePanel(vertical: false)
                .padding(.leading, Self.backSlot)
              HStack(spacing: 12) {
                LetterActions(model: model)
                WritingHelper(model: model, vertical: false)
                Spacer(minLength: 0)
                PenButton()
              }
            }
            mainColumn(landscape: false)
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
      // はじめての流れは、段がないので、右上に置く（ふだんは声の段の右端。D210）。
      if model.isOnboarding { PenButton().padding(24) }
    }
    // 字幕は、キャラクターの吹き出しに入れる（WritingHelper）。キャラクターのいない、はじめての流れだけ、
    // 書く場所の上に出す（D210・D216）。
    .overlay {
      CaptionBubble(onScreen: [model.guidance], inCharacter: !model.isOnboarding, top: 150)
    }
    .overlay {
      if model.showsCelebration, let rating = model.finishedRating, let char = model.currentChar {
        CelebrationView(
          rating: rating, char: char, apples: model.appleCount,
          onTap: { model.dismissCelebration() },
          frozenAt: Self.frozenCelebration
        )
        .accessibilityIdentifier("celebration")
      }
    }
    .animation(Motion.gentle, value: model.showsCelebration)
  }

  /// 「←」の幅（104）とすきま。1段目の字の矢印は、これだけ右に置く（D210）。
  static let backSlot: CGFloat = 120

  /// 確かめ用: ごほうびを止めて見せる秒数。
  private static var frozenCelebration: Double? {
    #if DEBUG
      UserDefaults.standard.bool(forKey: "freezeCelebration") ? 0.9 : nil
    #else
      nil
    #endif
  }

  /// 横向きの道具の帯は、パネルと反対の側。右ききは右、左ききは左。はじめての流れはパネルがないので右。
  private var toolsOnRight: Bool { panelOnLeft || model.isOnboarding }

  /// パネルは書く手と反対の側に置く（D154）。右利きなら左。
  private var panelOnLeft: Bool {
    ProgressStore.shared.currentProfile?.handedness != .left
  }

  private func sidePanel(vertical: Bool) -> some View {
    WritingPanel(model: model, vertical: vertical) {
      onLocked(model.script.entitlementScript)
    }
  }

  /// 状態の一言・書く場所・画の点・ボタン。
  private func mainColumn(landscape: Bool) -> some View {
    VStack(spacing: 12) {
      if model.isOnboarding {
        statusLine(landscape: landscape)
      }
      GeometryReader { proxy in
        let side =
          min(proxy.size.width, proxy.size.height) * (ProgressStore.shared.largeGrid ? 1 : 0.98)
        canvas
          .overlay(alignment: .bottom) { feedbackBadge }
          .frame(width: side, height: side)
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
      // 道具の帯は、書く場所の真下にくっつける（いまの字にだけ効くボタン。D210）。
      if !landscape { toolBar(vertical: false) }
      StrokeDots(total: model.strokeTotal, done: model.strokesDone)
        .frame(height: 48)
      #if DEBUG
        if UserDefaults.standard.bool(forKey: "debugControls") { debugControls }
      #endif
    }
  }

  /// いまの字にだけ効くボタン（どの段階でも「やりなおす」。D154）。書く場所にくっつけて、同じ見た目で並べる（D210）。
  @ViewBuilder
  private func toolBar(vertical: Bool) -> some View {
    if model.isOnboarding {
      // はじめての流れは「やりなおす」だけ（終わったらごほうびのあと自動で次へ）。
      if model.finishedRating == nil {
        ChildToolButton(title: "やりなおす", systemImage: "arrow.counterclockwise") {
          model.retryStep()
        }
        .frame(minHeight: vertical ? nil : 112)
        .simultaneousGesture(TapGesture().onEnded { model.cancelAutoAdvance() })
      }
    } else {
      ToolStrip(vertical: vertical) {
        if model.finishedRating != nil {
          ToolStripButton(title: "もういっこ", systemImage: "arrow.counterclockwise") {
            model.restartCharacter()
          }
          // 押してほしいのは、これ1つ（色つき）。
          ChildToolButton(
            title: "つぎの もじ", systemImage: "arrow.right.circle.fill", color: Theme.green
          ) {
            model.nextCharacter()
          }
        } else {
          ToolStripButton(title: "やりなおす", systemImage: "arrow.counterclockwise") {
            model.retryStep()
          }
          if model.step == .jibunde {
            // ④ だけに置く（②③は違う画が消えるので置かない。D56）。
            ToolStripButton(title: "ひとつ もどす", systemImage: "arrow.uturn.backward") {
              model.undo()
            }
            ToolStripButton(title: "ぜんぶ けす", systemImage: "trash") { model.clear() }
            ChildToolButton(
              title: "できた！", systemImage: "checkmark.circle.fill", color: Theme.green,
              highlighted: model.highlightsDone
            ) { model.judgeNow() }
          }
        }
      }
      // 押したら、次の字へ自動で進むのをやめる（D154）。
      .simultaneousGesture(TapGesture().onEnded { model.cancelAutoAdvance() })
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

  /// 判定の結果や、とめ・はね・はらいのヒントは、書く場所の下に重ねる（段を取らない。D210）。
  @ViewBuilder
  private var feedbackBadge: some View {
    if !model.isOnboarding,
      model.endingHint != nil || (model.finishedRating == nil && model.result != nil)
    {
      VStack(spacing: 4) {
        if let hint = model.endingHint {
          Label(hint.message, systemImage: "lightbulb.fill")
            .font(.ui(24, bold: true))
            .foregroundStyle(Theme.accent)
        }
        if model.finishedRating == nil, let result = model.result {
          ResultBadge(result: result)
        }
      }
      .padding(.horizontal, 20).padding(.vertical, 8)
      .background(.white.opacity(0.92), in: .rect(cornerRadius: 24))
      .padding(.bottom, 12)
      .allowsHitTesting(false)
    }
  }

  /// 判定の結果や、とめ・はね・はらいのヒント（はじめての流れ用の一言の段）。
  private func statusLine(landscape: Bool) -> some View {
    HStack(spacing: 16) {
      // 縦向きは、キャラクターのひとことをここに出す（パネルを1段にするため）。
      if !landscape, !model.isOnboarding { WritingHelper(model: model, vertical: false) }
      if model.isOnboarding {
        // 案内役のひとこと（はじめての流れ。パネルを出さないかわり）。
        Text(model.guidance)
          .font(.ui(32, bold: true))
          .foregroundStyle(Theme.ink)
          .accessibilityIdentifier("onboardingGuidance")
      }
      Spacer()
      if let hint = model.endingHint {
        Label(hint.message, systemImage: "lightbulb.fill")
          .font(.ui(24, bold: true))
          .foregroundStyle(Theme.accent)
      }
      if model.finishedRating == nil, let result = model.result {
        ResultBadge(result: result)
      }
      Spacer()
    }
    .frame(height: model.isOnboarding ? 64 : landscape ? 44 : 64)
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

/// 判定の結果（試作。ほめる演出は M0 で作り込む）。バツ印は使わない（§3.2）。
private struct ResultBadge: View {
  var result: JudgeResult

  var body: some View {
    VStack(alignment: .trailing, spacing: 4) {
      Text(title).font(.ui(32, bold: true)).foregroundStyle(color)
      #if DEBUG
        if !result.issues.isEmpty {
          Text(result.issues.map(describe).joined(separator: " / "))
            .font(.caption).foregroundStyle(.secondary)
        }
      #endif
    }
  }

  private var title: String {
    switch result.rating {
    case .hanamaru: "はなまる！"
    case .nijumaru: "にじゅうまる！"
    case .maru: "まる！"
    case nil: "もういちど かいてみよう"
    }
  }

  private var color: Color {
    switch result.rating {
    case .hanamaru: .pink
    case .nijumaru: .orange
    case .maru: .green
    case nil: .blue
    }
  }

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
}

#Preview {
  WritingCanvasView()
}
