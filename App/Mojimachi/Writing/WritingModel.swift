import ContentModel
import EntitlementKit
import Foundation
import JudgeKit
import Observation
import PracticeKit
import QuartzCore
import RecordKit
import SoundKit
import StrokeKit

/// 画面に描く1点（書く場所の座標、ポイント）。
struct DrawnPoint {
  var location: CGPoint
  var width: Double
  /// 書いたときのペンの色。あとで色を変えても、この線は変わらない（D88）。
  var color: PenColor = ProgressStore.shared.penColor
}

/// 書く画面の仮のモデル（M0 前半）。4ステップの流れは PracticeKit に任せる（D105）。
/// 画面と流れの状態は、あとで TCA に移す（D105）。
@Observable
final class WritingModel {
  /// 書き終えた画（表示用）。
  private(set) var strokes: [[DrawnPoint]] = []
  /// 入力を、画面に描く線と記録の線に直す。
  private(set) var recorder = StrokeRecorder()
  /// 書いている間と直後は「←」を効かせない（D101）。
  let activity: WritingActivity
  var side: Double {
    get { recorder.side }
    set { recorder.side = newValue }
  }

  /// 練習している字（D78 の M0 の字を順に）。
  private(set) var character: CharacterData?
  private var characterIndex = 0
  /// 順に練習する字（試作では M0 の字。文字の地図から入ったときは、その文字の表の順）。
  private var sequence = PackLibrary.m0Characters
  private(set) var script = KanaScript.hiragana
  /// 1文字の練習の流れ（§3.2）。
  private(set) var flow: PracticeFlow?
  /// ④ の判定の結果（D107）。
  private(set) var result: JudgeResult?
  /// 練習が終わったときのほめ方。
  private(set) var finishedRating: Rating?
  /// 書き始めを光らせる画（②③で違う画を書いたとき。D47）。
  private(set) var hintStroke: Int?
  /// 「できた！」を光らせるか（D77）。
  private(set) var highlightsDone = false
  /// 書いた画ごとの終わり方（D145）。見分けられなかった画は nil。
  private(set) var writtenEndings: [CharacterData.Ending?] = []
  /// 書いた画（マス 0〜1000。学習記録のアルバムと再生に使う。§3.8）。
  private var writtenLines: [Polyline] = []
  /// 直前のステップ（学習記録に、ステップが進んだか戻ったかを残すため）。
  private var lastStep: PracticeStep?
  /// 合格したうえで出す、終わり方のヒント（D145）。
  private(set) var endingHint: EndingHint?
  /// ① の書き順のアニメーションを始めた時刻。
  private(set) var animationStart: Date?
  /// 途中でペンを離して、続きを待っている線の数（D191）。
  private var pendingPieces = 0
  /// 続けて捨てた、ごく短い接触の数（D191）。
  private var discardedTouches = 0
  /// 続けてまちがえたとき、お手本の画を1回だけ見せる（D191）。
  private(set) var replay: ModelReplay?
  /// 書けなかったけれど、行き止まりを作らずに先へ進めた（ほめずに、いっしょに書こうと伝える。D191）。
  private(set) var rescued = false
  /// ④ で合わなかったとき、どの画がちがったか（色をつける画と、お手本で見せる画。D195）。
  private(set) var wrongFeedback: JudgeFeedback?
  /// 「できた！」を押したときの、やさしいひとこと（何も書いていない・形だけのずれ。D231）。次に書き始めるまで出す。
  private(set) var notice: String?
  /// はなまるのとき、余裕のある書きぶりだったら、きらきらを足す（評価は変えない。D232）。
  private(set) var sparkle = false
  /// 「まず かいてみよう」を言うたびに増える（キャラクターが小さく跳ねる合図。D231）。
  private(set) var nudges = 0
  /// すうじ あそび（D45・D67・D199）: 数字を書けたとき、ごほうびに見せるりんごの数。ごほうびで見せる。0 なら何も出さない。
  private(set) var appleCount = 0
  /// 1字書けたあとのごほうびの演出を出しているか（D152）。
  private(set) var showsCelebration = false
  private var replayTask: Task<Void, Never>?
  private var onboardingFinishTask: Task<Void, Never>?
  /// 判定のおまかせ設定（保護者用の画面と共通。D22）。
  var preset: JudgePreset {
    get { store.preset }
    set {
      guard newValue != store.preset else { return }
      store.preset = newValue
      restartCharacter()
    }
  }

  /// ④ に合格した「慣れた字」（試作ではアプリを閉じると消える）。ことばの画面と共通。
  private let store = ProgressStore.shared
  private var judgeTask: Task<Void, Never>?
  private var animationTask: Task<Void, Never>?
  /// 「みる」ボタンで書き順を見せ始めた時刻（どのステップでも押せる。D211）。見せていないときは nil。
  private(set) var watchStart: Date?
  private var watchTask: Task<Void, Never>?
  /// 指が着いたとき、書けない場面だった接触（最後に着いてから、次に着くまで）。
  private var ignoresTouch = false

  /// 字の声（字を言う・止める）。確かめるために差し替えられる（D209）。
  var speakLetter: (String) -> Void = { VoicePlayer.shared.speak($0) }
  var stopVoice: () -> Void = { VoicePlayer.shared.stop() }
  /// 決まった文を言う。画面を出るとき止められるよう、言った文を覚える（D232）。
  private func speakLine(_ line: VoiceLine) {
    spokenTexts.insert(line.text)
    VoicePlayer.shared.speak(line)
  }

  /// 画面を出るとき: この画面が言った声だけを止める（次の画面の声を切らない）。
  var stopOwnVoice: (Set<String>) -> Void = { VoicePlayer.shared.stop(ifSpeaking: $0) }
  /// この画面が言った文。
  private var spokenTexts: Set<String> = []

  /// はじめての流れの最初の1字（D23・D46）。「みる → なぞる」だけで終え、ごほうびのあとに呼ぶ。
  private let onboardingFinish: (@MainActor () -> Void)?
  var isOnboarding: Bool { onboardingFinish != nil }
  /// はじめての流れで、ごほうびのあと次へ進むまでの秒数。
  static let onboardingAdvanceSeconds = 2.5

  /// `start` を渡すと、その字から始める（文字の地図から。D101）。
  /// `onboardingFinish` を渡すと、その字だけを「みる → なぞる」で練習し、終わったら呼ぶ（D23）。
  init(
    activity: WritingActivity, start: Character? = nil,
    onboardingFinish: (@MainActor () -> Void)? = nil
  ) {
    self.activity = activity
    self.onboardingFinish = onboardingFinish
    if onboardingFinish != nil, let start {
      sequence = [start]
    } else if let start, let startScript = KanaTable.script(of: start) {
      let entitlements = PurchaseStore.shared.entitlements
      script = startScript
      sequence = KanaTable.practiceOrder(startScript).filter {
        entitlements.canWrite($0, in: startScript.entitlementScript)
      }
      characterIndex = sequence.firstIndex(of: start) ?? 0
    }
    loadCharacter()
    // 声は、画面に入ったとき（`announceLetter()`）と、字が変わったときだけ。ここでは出さない（D209）。
  }

  var step: PracticeStep? { flow?.step }

  /// 次の字（鍵のかかった字は飛ばす。D154）。
  func nextCharacter() {
    characterIndex = (characterIndex + 1) % sequence.count
    switchedLetter()
  }

  /// 前の字。
  func previousCharacter() {
    characterIndex = (characterIndex - 1 + sequence.count) % sequence.count
    switchedLetter()
  }

  /// 字を変えた: 前の字の声と、予定していた動きを止めて、新しい字を1回だけ言う（D209）。
  private func switchedLetter() {
    stopVoice()
    loadCharacter()
    announceLetter()
  }

  /// いまの字を言う。画面に入ったとき、字が変わったとき、スピーカーのボタンを押したときだけ（D209）。
  func announceLetter() {
    guard let char = character?.char else { return }
    spokenTexts.insert(char)
    speakLetter(char)
  }

  /// 画面を出ているとき: 声と、予定していた動きを止める（D209）。
  func stopAll() {
    stopOwnVoice(spokenTexts)
    cancelAutoAdvance()
    judgeTask?.cancel()
    animationTask?.cancel()
    watchTask?.cancel()
    replayTask?.cancel()
  }

  /// 「みる」（どのステップでも。D211）。書き順のアニメーションをもう一度見せる。書いた線と進み具合は変えない。
  /// ① みる の アニメーションが動いているあいだは、同じものを見せているので、押しても何もしない。
  var canWatch: Bool { step != .miru && finishedRating == nil }

  func watch() {
    guard canWatch, let count = character?.strokes.count else { return }
    cancelAutoAdvance()
    judgeTask?.cancel()
    highlightsDone = false
    let start = Date()
    watchStart = start
    watchTask?.cancel()
    let total = CanvasDrawing.watchTotal(strokeCount: count) + 0.3
    watchTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(total))
      guard !Task.isCancelled else { return }
      self?.watchStart = nil
      self?.scheduleJudge()
    }
  }

  /// その字へ移る（パネルの行の表から。D154）。鍵のかかった字は移らない。
  func jump(to char: Character) {
    guard let index = sequence.firstIndex(of: char) else { return }
    guard index != characterIndex else { return }
    characterIndex = index
    switchedLetter()
  }

  /// その字に鍵がかかっているか（おためしの字は開いている。D90・D94）。
  func isLocked(_ char: Character) -> Bool {
    !PurchaseStore.shared.entitlements.canWrite(char, in: script.entitlementScript)
  }

  /// いまの字がある行（パネルの小さな表に出す）。
  var currentRow: KanaRow? {
    currentChar.flatMap { KanaTable.row(of: $0, script: script) }
  }

  var currentChar: Character? { character?.char.first }

  /// アルファベットを書くときの4本の線の高さ（D180）。かなと数字は nil（十字の補助線）。
  var letterLines: [Double]? {
    guard script == .abc, let char = currentChar, AbcTable.page(of: char) != .digits else {
      return nil
    }
    return AbcTable.guideLines
  }

  /// はなまるをもらった字の ID の集まり（行の表・地図の印に使う。D232）。
  var hanamaruIDs: Set<String> { store.mastered }

  func hasHanamaru(_ char: Character, in ids: Set<String>) -> Bool {
    KanaTable.characterID(char, script: script).map(ids.contains) ?? false
  }

  /// 4つの石（みる → なぞる → うすく → じぶんで。D232）。いま立っている石の番号。終わったら nil。
  var currentStone: Int? {
    if finishedRating != nil { return nil }
    switch step {
    case .miru: return 0
    case .nazoru: return 1
    case .usuku: return 2
    case .jibunde: return 3
    case nil: return nil
    }
  }

  /// 終えた石の数（左から数える）。はなまる = 4、にじゅうまるで終えた = 3、なぞって終えた = 2。
  var completedStones: Int {
    if let rating = finishedRating {
      switch rating {
      case .hanamaru: return 4
      case .nijumaru: return 3
      case .maru: return 2
      }
    }
    return currentStone ?? 0
  }

  /// 前後の字（パネルの矢印に使う。1つしかなければ nil）。
  var hasNeighbors: Bool { sequence.count > 1 }

  /// 画の数と、書けた画の数（画の点に使う。D152）。
  var strokeTotal: Int { character?.strokes.count ?? 0 }
  var strokesDone: Int {
    if finishedRating != nil { return strokeTotal }
    // ②③は、続きから書く途中の線を数えない（D191）。
    if step != .jibunde, let flow { return min(flow.strokes.count, strokeTotal) }
    return min(strokes.count, strokeTotal)
  }

  /// パネルのキャラクターが言う短いひとこと（D150）。
  var guidance: String {
    if rescued {
      // ④ をやり直しても合格できず、にじゅうまるで終えた（D232）。
      return finishedRating == .nijumaru ? VoiceLine.jibundeExit.text : "つぎは いっしょに かこうね"
    }
    if let feedback = wrongFeedback, finishedRating == nil {
      return Self.message(for: feedback)
    }
    if let notice, finishedRating == nil { return notice }
    if finishedRating != nil {
      // 終わり方のヒントも、キャラクターの吹き出しに入れる（言葉は1か所。D218）。
      let praise = VoiceLine.jibundePass.text
      return endingHint.map { "\(praise)\n\($0.message)" } ?? praise
    }
    if hintStroke != nil { return "ここから かいてみよう" }
    switch step {
    case .miru: return "よく みてね"
    case .nazoru: return "ここから かいてみよう"
    case .usuku: return "おもいだして かいてみよう"
    case .jibunde: return VoiceLine.jibundeIntro.text
    case nil: return "たのしく かこうね！"
    }
  }

  /// 言う声。ほめ言葉が事実に合わないときは、中立の言葉（D232）。
  static func voiceLine(for feedback: JudgeFeedback) -> VoiceLine {
    guard feedback.praiseFits else { return .zukanHint }
    return switch feedback.kind {
    case .shape: .jibundeShape
    case .order: .jibundeOrder
    case .direction: .jibundeDirection
    default: .zukanHint
    }
  }

  /// まちがいを見せるときの、やさしいひとこと（D195。バツや「まちがい」は使わない）。
  /// ほめ言葉が事実に合わないときは、ほめない言葉にする（D232）。
  static func message(for feedback: JudgeFeedback) -> String {
    switch feedback.kind {
    case .order, .direction, .shape:
      voiceLine(for: feedback).text
    case .missingStroke: "つぎは ここを かいてみよう"
    case .extraStroke: "ここは いらないかも"
    case .mirrored: "むきを みてみよう"
    }
  }

  /// 「やりなおす」（どの段階でも。D154）。いまの段階を最初から書き直す。
  /// ④ では「ぜんぶ けす」と同じに、書き終わりの合図の待ちもやり直す。
  func retryStep() {
    guard finishedRating == nil else {
      restartCharacter()
      return
    }
    judgeTask?.cancel()
    animationTask?.cancel()
    animationStart = nil
    highlightsDone = false
    result = nil
    endingHint = nil
    strokes = []
    writtenEndings = []
    writtenLines = []
    hintStroke = nil
    pendingPieces = 0
    clearFeedback()
    apply(flow?.handle(.restartStep) ?? [])
  }

  /// はじめての流れの、次の画面へ進む予定をやめる（子どもがボタンやごほうびに触ったとき。D154）。
  /// ふだんの練習は、書けたあと自動では進まない（D218）。
  func cancelAutoAdvance() {
    onboardingFinishTask?.cancel()
    onboardingFinishTask = nil
  }

  /// ごほうびの演出を閉じる（自動の移動もやめる）。
  func dismissCelebration() {
    cancelAutoAdvance()
    showsCelebration = false
    finishOnboardingLetter()
  }

  /// すうじ あそび（D45・D67・D199）: 数字の N（1〜9）を書けたら、ごほうびに りんごを N 個見せる。
  /// まちの かごの りんごは、書いた記録から決まる（`NumberPlay.appleCount`）。ここでは物を置かない。
  /// おためしでは「1」だけ（`canPlayNumber`）。
  private func showApples() {
    guard script == .abc, !isOnboarding, let char = currentChar,
      PurchaseStore.shared.entitlements.canPlayNumber(char)
    else { return }
    appleCount = NumberPlay.apples(for: char)
  }

  /// はじめての流れ: 最初の1字が終わった。次の画面へ（1回だけ）。
  private func finishOnboardingLetter() {
    guard let finish = onboardingFinish, finishedRating != nil else { return }
    onboardingFinishTask?.cancel()
    onboardingFinishTask = nil
    finish()
  }

  private func scheduleOnboardingAdvance() {
    cancelAutoAdvance()
    #if DEBUG
      // 確かめ用: `-freezeCelebration YES` で、ごほうびの画面を止めたままにする。
      if UserDefaults.standard.bool(forKey: "freezeCelebration") { return }
    #endif
    // 最初の1字は、ごほうびを見せたあと次の画面へ（くり返さない）。
    onboardingFinishTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.onboardingAdvanceSeconds))
      guard !Task.isCancelled else { return }
      self?.finishOnboardingLetter()
    }
  }

  /// 同じ字を最初からやり直す。
  func restartCharacter() {
    loadCharacter()
  }

  /// 「できた！」（④。D56）。いつでも押せる。押したら、かならず何か返す（D231）。
  func judgeNow() {
    judgeTask?.cancel()
    highlightsDone = false
    // 合わなかった字が紙に残ったまま、もう一度押されたとき: 流れの中の線は空なので、
    // 同じ結果をもう一度見せる（何も起きないように見せない。D231）。
    if step == .jibunde, !strokes.isEmpty, flow?.strokes.isEmpty == true, let result,
      !result.passed
    {
      clearFeedback()
      showFeedback(for: result)
      showFallbackNotice(for: result)
      return
    }
    apply(flow?.handle(.doneWriting) ?? [])
  }

  /// 合わなかったのに、色をつける画も見せる画もないとき（形だけのずれなど）の、やさしいひとこと（D231）。
  private func showFallbackNotice(for result: JudgeResult) {
    guard !result.passed, wrongFeedback == nil else { return }
    notice = "もういちど かいてみよう"
  }

  /// 「ひとつ もどす」（④。D56）。
  func undo() {
    guard step == .jibunde, !strokes.isEmpty else { return }
    clearFeedback()
    strokes.removeLast()
    if !writtenEndings.isEmpty { writtenEndings.removeLast() }
    if !writtenLines.isEmpty { writtenLines.removeLast() }
    apply(flow?.handle(.undo) ?? [])
  }

  /// 「ぜんぶ けす」（④。D56）。
  func clear() {
    guard step == .jibunde else { return }
    clearFeedback()
    strokes = []
    writtenEndings = []
    writtenLines = []
    apply(flow?.handle(.clear) ?? [])
  }

  private func loadCharacter() {
    judgeTask?.cancel()
    animationTask?.cancel()
    watchTask?.cancel()
    watchStart = nil
    replayTask?.cancel()
    cancelAutoAdvance()
    showsCelebration = false
    appleCount = 0
    character = PackLibrary.character(sequence[characterIndex], script: script)
    strokes = []
    writtenEndings = []
    writtenLines = []
    endingHint = nil
    result = nil
    finishedRating = nil
    hintStroke = nil
    pendingPieces = 0
    clearFeedback()
    rescued = false
    sparkle = false
    highlightsDone = false
    guard let character else {
      flow = nil
      return
    }
    flow = PracticeFlow(
      character: character, preset: preset,
      mastered: !isOnboarding && store.mastered.contains(character.id),
      nazoruOnly: isOnboarding)
    lastStep = flow?.step
    if flow?.step == .miru { startAnimation() }
  }

  /// ① みる: 書き順のアニメーション。終わったら ② に進む。
  private func startAnimation() {
    guard let count = character?.strokes.count else { return }
    animationStart = Date()
    let total = CanvasDrawing.watchTotal(strokeCount: count)
    animationTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(total))
      guard !Task.isCancelled, let self else { return }
      self.animationStart = nil
      self.apply(self.flow?.handle(.animationFinished) ?? [])
    }
  }

  /// 続きから書いた線を、1画にまとめる（D191）。
  private func mergePieces() {
    strokes.mergeTail(pieces: pendingPieces) { $0.flatMap { $0 } }
    writtenEndings.mergeTail(pieces: pendingPieces) { $0.last ?? nil }
    writtenLines.mergeTail(pieces: pendingPieces) { $0.flatMap { $0 } }
    pendingPieces = 0
  }

  /// お手本の画を1回だけ動かして見せる（D191）。
  /// `delay` 秒あとから動かす。`line` があれば、動かし始めに声で言う（D195）。
  private func startReplay(stroke: Int, delay: Double = 0, line: VoiceLine? = nil) {
    replay = ModelReplay(stroke: stroke, start: Date().addingTimeInterval(delay))
    replayTask?.cancel()
    replayTask = Task { [weak self] in
      if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
      guard !Task.isCancelled else { return }
      if let line {
        self?.spokenTexts.insert(line.text)
        VoicePlayer.shared.speak(line)
      }
      try? await Task.sleep(for: .seconds(ModelReplay.duration + 0.3))
      guard !Task.isCancelled else { return }
      self?.replay = nil
    }
  }

  /// まちがいの見せ方と、動かしているお手本を消す。
  private func clearFeedback() {
    wrongFeedback = nil
    notice = nil
    replay = nil
    replayTask?.cancel()
  }

  /// ④ で合わなかったとき、最初にちがった画に色をつけ、少しあとにお手本の正しい書き方を1回動かす（D195）。
  private func showFeedback(for result: JudgeResult) {
    guard let character, step == .jibunde,
      let feedback = JudgeFeedback(
        result: result, writtenCount: strokes.count, modelCount: character.strokes.count)
    else { return }
    wrongFeedback = feedback
    if let modelStroke = feedback.modelStroke, character.strokes.indices.contains(modelStroke) {
      startReplay(stroke: modelStroke, delay: 0.8, line: Self.voiceLine(for: feedback))
    }
  }

  /// 流れからの指示を画面に映す。
  private func apply(_ effects: [PracticeEffect]) {
    // この回で流れが終わるか（終わるときは、やり直しの見せ方・声・記録を出さない。D232）。
    let finishing = effects.contains {
      if case .finished = $0 { true } else { false }
    }
    for effect in effects {
      switch effect {
      case .keepStroke:
        hintStroke = nil
        replay = nil
        mergePieces()
        // 1画書けたら、ド→レ→ミと高くなる音（§3.9）。
        SoundPlayer.shared.play(.stroke(max(strokes.count - 1, 0)))
      case .rejectStroke(let hint):
        // 違う画はふわっと消して、書き始めを光らせる（D47）。続きから書く途中の線も、まとめて消す（D191）。
        strokes.removeTail(pieces: pendingPieces)
        writtenEndings.removeTail(pieces: pendingPieces)
        writtenLines.removeTail(pieces: pendingPieces)
        pendingPieces = 0
        hintStroke = hint
      case .keepPartial:
        // 途中で離した線は残して、続きから書けるようにする（D56 ③・D191）。
        pendingPieces += 1
      case .dropPartial:
        strokes.removeBeforeLast(pieces: pendingPieces)
        writtenEndings.removeBeforeLast(pieces: pendingPieces)
        writtenLines.removeBeforeLast(pieces: pendingPieces)
        pendingPieces = 0
      case .replayModel(let stroke):
        startReplay(stroke: stroke)
      case .stepChanged(let step):
        recordStepChange(from: lastStep, to: step)
        lastStep = step
        pendingPieces = 0
        clearFeedback()
        strokes = []
        writtenEndings = []
        writtenLines = []
        hintStroke = nil
        if step == .miru { startAnimation() }
        // ④ に入ったとき、あと ひとつで はなまると伝える（D232）。
        if step == .jibunde, !isOnboarding { speakLine(.jibundeIntro) }
      case .showResult(let result):
        self.result = result
        // 流れが終わる回（にじゅうまるで終える）は、「もういちど みてみよう」の声とお手本を出さず、
        // 学習記録も `.finished` の救済の1行だけにする（D232）。
        if !result.passed, !finishing {
          showFeedback(for: result)
          showFallbackNotice(for: result)
          record(stage: .jibunde, passed: false, issues: result.issues)
        }
      case .nothingWritten:
        // まだ何も書いていない。ことばだけでやさしく伝える（声のファイルは増やさない。D231）。
        notice = "まず ここに かいてみよう"
        nudges += 1
      case .finished(let rating, let rescued):
        finishedRating = rating
        self.rescued = rescued
        // 書けなかった字は、ほめる演出を出さない。いっしょに書こうと伝えて、先へ進む（D191）。
        showsCelebration = !rescued
        if !rescued { SoundPlayer.shared.play(.praise) }
        sparkle = !rescued && (result?.sparkle ?? false)
        if !rescued, step == .jibunde { speakLine(.jibundePass) }
        if rescued, rating == .nijumaru {
          // 流れが終わるので、動いているお手本や予約を止める。紙に小さな にじゅうまるを出す（D232）。
          clearFeedback()
          SoundPlayer.shared.play(.appear)
          speakLine(.jibundeExit)
        }
        if !rescued { showApples() }
        if let stage = step.flatMap(Self.recordStage) {
          record(stage: stage, passed: !rescued, rescued: rescued, issues: result?.issues ?? [])
        }
        if !rescued, step == .jibunde, let mismatch = endingMismatch() {
          // 終わり方がお手本と違うときは、やさしいヒントだけ出す。実機で合わせるまでは、
          // はなまるは下げず、自動で進むのも止めない（読めるよう少し長く待つ。D192）。
          if store.showsEndingHints { endingHint = mismatch }
        }
        // 書けたあとは、自動で次の字へ進まない。子どもが自分の字を見て、「つぎの もじ」を押す（D218）。
        if isOnboarding { scheduleOnboardingAdvance() }
      }
    }
  }

  #if DEBUG
    /// 確かめ用: お手本の中心線をそのまま書いたことにして、流れを進める（シミュレータでは線を書けないため）。
    /// 起動の引数 `-simulateWriting YES` で最後まで、`-simulateUntil nazoru` などでそのステップまで進める。
    func simulateModelWriting(until target: PracticeStep? = nil) {
      guard let character else { return }
      animationTask?.cancel()
      animationStart = nil
      var guardCount = 0
      while let flow, !flow.finished, flow.step != target, guardCount < 100 {
        guardCount += 1
        if flow.step == .miru {
          apply(self.flow?.handle(.animationFinished) ?? [])
          continue
        }
        // `-simulateWrong order` で2画目と1画目を入れ替えて（`direction` なら最後の画をぎゃくに）書いたことにする（D195 の確かめ用）。
        var lines = character.strokes.map { $0.centerlinePoints() }
        let wrong =
          self.flow?.step == .jibunde ? UserDefaults.standard.string(forKey: "simulateWrong") : nil
        switch wrong {
        case "order" where lines.count > 1: lines.swapAt(0, 1)
        case "direction": if let last = lines.indices.last { lines[last].reverse() }
        default: break
        }
        for line in lines {
          // `-simulateStrokes 2` で、2画まで書いたところで止める（確かめ用）。
          let limit = UserDefaults.standard.integer(forKey: "simulateStrokes")
          if limit > 0, strokes.count >= limit { return }
          strokes.append(recorder.drawn(line))
          writtenLines.append(line)
          // `-simulateEndingHint YES` で、どの画も「とめ」で書いたことにする（ヒントの確かめ用）。
          writtenEndings.append(
            UserDefaults.standard.bool(forKey: "simulateEndingHint") ? .tome : nil)
          apply(self.flow?.handle(.strokeEnded(line)) ?? [])
        }
        if self.flow?.step == .jibunde, target != .jibunde {
          apply(self.flow?.handle(.doneWriting) ?? [])
        }
        if wrong != nil { return }
      }
    }
  #endif

  /// 書き終わりの合図（④。D56・D77 の試作）。お手本の画数まで書いて1秒止まったら判定し、
  /// 足りないまま3秒止まったら「できた！」を光らせる。
  private func scheduleJudge() {
    judgeTask?.cancel()
    highlightsDone = false
    guard step == .jibunde, let signal = flow?.endSignal, !strokes.isEmpty else { return }
    judgeTask = Task { [weak self] in
      // 書き終わりの合図（D77）: すべての画に当てはまったら1秒で判定、
      // 足りなければ3秒で「できた！」を光らせ、3画以上多ければすぐ光らせる。
      switch signal {
      case .highlightNow:
        self?.highlightsDone = true
      case .judgeAfterPause:
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled else { return }
        self?.judgeNow()
      case .highlightAfterPause:
        try? await Task.sleep(for: .seconds(3))
        guard !Task.isCancelled else { return }
        self?.highlightsDone = true
      }
    }
  }

  private static func recordStage(_ step: PracticeStep) -> CharacterRecord.Stage? {
    switch step {
    case .miru: nil
    case .nazoru: .nazoru
    case .usuku: .usuku
    case .jibunde: .jibunde
    }
  }

  /// ステップが進んだら前のステップを合格として、戻ったら書き直しとして残す（§3.8）。
  private func recordStepChange(from old: PracticeStep?, to new: PracticeStep) {
    guard let old, let stage = Self.recordStage(old), old != new else { return }
    let forward = Self.recordStage(new).map { $0 > stage } ?? false
    record(stage: stage, passed: forward, issues: [])
  }

  /// 学習記録に1行足す（D25・D44）。
  private func record(
    stage: CharacterRecord.Stage, passed: Bool, rescued: Bool = false, issues: [JudgeIssue]
  ) {
    guard let character else { return }
    var reasons = issues.map(RecordMapping.reason)
    store.record(
      CharacterRecord(
        date: Date(), characterID: character.id, stage: stage, passed: passed, rescued: rescued,
        reasons: Array(Set(reasons)).sorted { $0.rawValue < $1.rawValue },
        strokes: RecordMapping.strokes(writtenLines)))
  }

  func handle(_ event: StrokeInputEvent, convert: (CGPoint) -> CGPoint) {
    activity.track(event)
    // 「みる」を見せているあいだに指が着いた接触は、見せ終わっても、指を離すまで（次の着くまで）書きに入れない。
    if case .began = event {
      ignoresTouch = step == nil || step == .miru || finishedRating != nil || watchStart != nil
    }
    guard !ignoresTouch, let step, step != .miru, finishedRating == nil, watchStart == nil else {
      return
    }
    if case .began = event {
      judgeTask?.cancel()
      highlightsDone = false
      notice = nil
      if let character {
        recorder.accidentalTouch = AccidentalTouch(
          character: character, expectedStroke: step == .jibunde ? nil : flow?.expectedStroke)
      }
      if result != nil, result?.passed == false {
        // ④ で合わなかったあとに書き始めたら、書き直しとして始める。
        clearFeedback()
        result = nil
        strokes = []
        writtenEndings = []
        writtenLines = []
      }
    }
    guard let finished = recorder.handle(event, convert: convert) else {
      endedWithoutStroke(event)
      return
    }
    discardedTouches = 0
    strokes.append(finished.drawn)
    writtenEndings.append(EndingAnalysis.classify(finished.line, times: finished.times))
    writtenLines.append(finished.line)
    apply(flow?.handle(.strokeEnded(finished.line)) ?? [])
    scheduleJudge()
  }

  /// 画にならなかった接触（ちょんと触れた・手のひらで取り消した）が終わったとき。
  /// 触れたときに止めた「書き終わりの合図」を、もう一度かける（D191）。
  /// ②③で何度も続くときは、次に書く画の書き始めを光らせて、どこから書くかを伝える。
  func endedWithoutStroke(_ event: StrokeInputEvent) {
    switch event {
    case .ended, .cancelled:
      if recorder.lastEndWasDiscarded {
        discardedTouches += 1
        if discardedTouches >= 3, step == .nazoru || step == .usuku, let flow {
          hintStroke = flow.expectedStroke
        }
      }
      scheduleJudge()
    default:
      break
    }
  }

  /// ④ で合格したとき、終わり方がお手本と違う最初の画を探す（D145）。
  /// 分けた線・つなげた線は画の対応がずれるので出さない。
  /// アルファベット・数字には出さない（D145）。お手本に終わり方が決まっていない画は見ない。
  private func endingMismatch() -> EndingHint? {
    guard script != .abc, let character, result?.splitOrJoined != true,
      result?.usedAlternate != true
    else {
      return nil
    }
    let model = character.strokes.map(\.end)
    guard let index = EndingAnalysis.hintStroke(model: model, written: writtenEndings),
      let expected = model[index]
    else { return nil }
    return EndingHint(stroke: index, expected: expected)
  }
}

/// 終わり方のヒント（D145）。
struct EndingHint: Equatable {
  var stroke: Int
  var expected: CharacterData.Ending

  /// 子どもに見せることば（ひらがな。§3.2）。
  var message: String {
    switch expected {
    case .tome: "ここは ぴたっと とめると きれいだよ"
    case .hane: "ここは ぴょんと はねると きれいだよ"
    case .harai: "ここは すーっと はらうと きれいだよ"
    }
  }
}
