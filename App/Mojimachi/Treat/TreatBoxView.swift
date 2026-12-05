import RecordKit
import SoundKit
import SwiftUI

/// おたのしみ ボックスの絵（箱と ふた。もとの SVG は `Content/Art/parts/otanoshimi-*.svg`）。
/// ふたは別の絵なので、あけるときに はずせる。
struct TreatBoxArt: View {
  var size: CGFloat
  /// ふたの ずれ（0 = しまっている、1 = あいている）。
  var open: CGFloat = 0
  /// ふたの かたむき（度。ゆらすとき）。
  var wobble: Double = 0
  /// ふたを出すか（「動きを減らす」で、あいたあとは出さない）。
  var showsLid = true

  var body: some View {
    ZStack {
      Image("part-otanoshimi-box").resizable().scaledToFit()
      if showsLid {
        Image("part-otanoshimi-lid").resizable().scaledToFit()
          // あくと、ふたは 右へ とんで、箱のよこに ころんと落ちる。
          .rotationEffect(.degrees(wobble + Double(open) * 52), anchor: .center)
          .offset(x: size * 0.6 * open, y: size * 0.2 * open)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

/// おたのしみ ボックスを あける画面（§3.3・D212・D219）。箱が待っているとき、ホームの上に出る。
/// 後ろは ぼかして、題の文字は出さない。字幕は、下の1行（「まちに はる」と同じ場所）に出す。
/// 箱は、ホームの「たからもの」のボタンから飛び出し、閉じるときは そこへ吸いこまれる。
/// 箱を押すと、ゆれて ふたが とび、ステッカーと光が真ん中に出て、箱は下へ さがる。あけたあとは、どこを押しても閉じる。
/// あける前は、右上の「×」で閉じる（後ろを押しても閉じない）。
/// 短く（約2秒）、やさしく。「動きを減らす」なら、ゆらさず ふわっと出す。
struct TreatBoxOpeningView: View {
  /// ホームの「たからもの」のボタンの場所（画面全体の座標）。箱が飛び出す・戻る先。
  var origin: CGRect = .zero
  /// 出たステッカーを まちに貼りに行く。
  var onTown: () -> Void
  var onClose: () -> Void

  private enum Stage { case closed, shaking, opened }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var stage: Stage = .closed
  @State private var sticker: OwnedSticker?
  @State private var wobble = 0.0
  @State private var lift: CGFloat = 0
  @State private var arrived = false
  @State private var showsButtons = false
  @State private var openedAt = Date()
  /// 箱が「たからもの」のボタンの所にいるか（出る前と、閉じるとき）。
  @State private var away = true
  /// 開けたあと、箱が下へ さがった度合い（0 → 1）。
  @State private var lowered: CGFloat = 0
  private let store = ProgressStore.shared

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      // 画面全体（安全な領域の外もふくむ）の中での、真ん中。
      let frame = proxy.frame(in: .global)
      let center = CGPoint(x: frame.midX, y: frame.midY)
      let fly = flyOffset(from: center)
      ZStack {
        backdrop
        // 箱・光・ステッカー（ひとまとまりで、飛び出す・吸いこまれる）。
        stageContent(size: size)
          .offset(x: away ? fly.width : 0, y: away ? fly.height : 0)
          .scaleEffect(away ? 0.2 : 1)
          .opacity(away ? 0 : 1)
        footer
          .frame(height: 200, alignment: .bottom)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
          .padding(.bottom, 72)
          .opacity(away ? 0 : 1)
        if stage == .closed {
          closeButton
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(.top, 36)
            .padding(.trailing, 28)
            .opacity(away ? 0 : 1)
        }
        if stage == .opened, !reduceMotion {
          TimelineView(.animation) { timeline in
            Confetti(time: timeline.date.timeIntervalSince(openedAt))
          }
          .allowsHitTesting(false)
          .ignoresSafeArea()
        }
      }
      .frame(width: size.width, height: size.height)
    }
    .ignoresSafeArea()
    .accessibilityElement(children: .contain)
    .accessibilityAddTraits(.isModal)
    .accessibilityIdentifier("treatBoxOpening")
    .onAppear {
      VoicePlayer.shared.speak(.treatBoxOpen)
      if UITesting.isOn {
        // UI テストでは、飛び出す動きを省く（動いている最中は、押す場所がずれるため）。
        away = false
      } else {
        withAnimation(reduceMotion ? Motion.gentle : .spring(duration: 0.6, bounce: 0.3)) {
          away = false
        }
      }
      #if DEBUG
        // 確かめ用: `-treatBox opened` で、あいたところから見せる。
        if UserDefaults.standard.string(forKey: "treatBox") == "opened" { open() }
      #endif
    }
  }

  /// 「たからもの」のボタンの真ん中まで、どれだけ離れているか（わからなければ、その場で小さくなるだけ）。
  private func flyOffset(from center: CGPoint) -> CGSize {
    guard origin != .zero else { return .zero }
    return CGSize(width: origin.midX - center.x, height: origin.midY - center.y)
  }

  /// ぼかして、あたたかい紫を うすくのせる。あける前は、押しても何も起きない。あけたあとは、どこを押しても閉じる。
  private var backdrop: some View {
    Rectangle()
      .fill(.ultraThinMaterial)
      .overlay(Color(red: 0.3, green: 0.2, blue: 0.4).opacity(away ? 0 : 0.55))
      .ignoresSafeArea()
      .contentShape(.rect)
      .onTapGesture { if stage == .opened, showsButtons { dismiss() } }
      .accessibilityHidden(true)
  }

  /// 右上の「×」（あける前だけ。押せる部分は 104pt）。
  private var closeButton: some View {
    Button {
      dismiss()
    } label: {
      Image(systemName: "xmark")
        .font(.system(size: 36, weight: .bold))
        .foregroundStyle(Theme.ink)
        .frame(width: 88, height: 88)
        .background(.white, in: .circle)
        .softShadow()
        .frame(width: 104, height: 104)
        .contentShape(.circle)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("とじる")
    .accessibilityIdentifier("treatBoxDismiss")
  }

  /// 箱と、出てくるステッカー。箱は大きなボタン（押せる部分は 300pt 角）。
  /// ステッカーと光は画面の真ん中に、箱は あけると 下へ さがって小さくなる。
  private func stageContent(size: CGSize) -> some View {
    let boxScale = 1 - 0.38 * lowered
    let boxDrop = (size.height * 0.5 - 220) * lowered * 0.62
    return ZStack {
      // 光: ステッカーの後ろで ふわっと広がる。
      Circle()
        .fill(
          RadialGradient(
            colors: [Theme.yellow.opacity(0.9), Theme.yellow.opacity(0)], center: .center,
            startRadius: 10, endRadius: 210)
        )
        .frame(width: 420, height: 420)
        .scaleEffect(arrived ? 1 : 0.2)
        .opacity(arrived ? 1 : 0)
        .offset(y: -60)
      if let sticker {
        Image(StickerArt.assetName(sticker.sticker))
          .resizable().scaledToFit()
          .frame(width: 230, height: 230)
          .scaleEffect(arrived ? 1 : 0.25)
          .opacity(arrived ? 1 : 0)
          .offset(y: arrived || reduceMotion ? -60 : 160)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel("ステッカー、\(StickerArt.name(sticker.sticker))")
          .accessibilityAddTraits(.isImage)
          .accessibilityIdentifier("treatSticker")
      }
      Button {
        open()
      } label: {
        TimelineView(.animation(paused: reduceMotion || stage != .closed)) { timeline in
          // あける前は、やさしく はねて「押してね」と知らせる。
          let t = timeline.date.timeIntervalSinceReferenceDate
          let hop = stage == .closed && !reduceMotion ? abs(sin(t * 2.6)) * 18 : 0
          TreatBoxArt(
            size: 300, open: reduceMotion ? 0 : lift, wobble: wobble,
            showsLid: !(reduceMotion && stage == .opened)
          )
          .offset(y: -hop)
        }
        .contentShape(.rect)
      }
      .buttonStyle(.childPress)
      .scaleEffect(boxScale)
      .offset(y: boxDrop + 20)
      // 無効にすると絵が うすくなるので、押せなくするだけにする。
      .allowsHitTesting(stage == .closed)
      .accessibilityLabel("おたのしみ ボックスを あける")
      .accessibilityIdentifier("treatBoxOpen")
    }
    .frame(width: 440, height: 520)
  }

  /// 下の1行。字幕（声を読んでいるあいだ）か、「おして あけよう」。あけたあとは「まちに はる」。
  @ViewBuilder private var footer: some View {
    switch stage {
    case .closed:
      SpeechBubble(
        VoicePlayer.shared.caption ?? String(localized: "おして あけよう"), tail: .up, size: 34)
    case .shaking:
      Color.clear.frame(height: 104)
    case .opened:
      ZStack {
        if showsButtons {
          Button {
            onTown()
          } label: {
            Label("まちに はる", systemImage: "house.fill")
          }
          .buttonStyle(PillButtonStyle(color: Theme.green, minWidth: 300))
          .accessibilityIdentifier("treatBoxToTown")
          .transition(.scale(scale: 0.8).combined(with: .opacity))
        } else if let caption = VoicePlayer.shared.caption {
          SpeechBubble(caption, tail: .up, size: 34)
        }
      }
      .frame(minHeight: 104)
      .animation(Motion.pop, value: showsButtons)
    }
  }

  /// 閉じる。箱が「たからもの」のボタンへ吸いこまれてから、画面を片づける。
  private func dismiss() {
    guard !away else { return }
    withAnimation(Motion.gentle) { away = true }
    Task {
      try? await Task.sleep(for: .seconds(UITesting.seconds(0.35, uiTesting: 0.05)))
      onClose()
    }
  }

  /// あける。ここで初めて、ステッカーの行を足す（字を5字書くごとに1つ、1日に3つまで。`StickerBook.boxState`）。
  private func open() {
    guard stage == .closed else { return }
    guard let got = store.openTreatBox() else {
      // あけられなかった（もう あけた など）。エラーは出さず、そっと閉じる（D117）。
      onClose()
      return
    }
    sticker = got
    stage = .shaking
    SoundPlayer.shared.play(.gather)
    Task {
      if !reduceMotion {
        withAnimation(.easeInOut(duration: 0.07).repeatCount(7, autoreverses: true)) { wobble = 7 }
        try? await Task.sleep(for: .seconds(UITesting.seconds(0.55, uiTesting: 0.05)))
        wobble = 0
      }
      stage = .opened
      openedAt = Date()
      SoundPlayer.shared.play(.sparkle)
      if reduceMotion {
        withAnimation(.easeOut(duration: 0.3)) {
          arrived = true
          lowered = 1
        }
      } else {
        withAnimation(.spring(duration: 0.45, bounce: 0.3)) { lift = 1 }
        withAnimation(.spring(duration: 0.6, bounce: 0.45).delay(0.12)) { arrived = true }
        withAnimation(.spring(duration: 0.6, bounce: 0.25).delay(0.1)) { lowered = 1 }
      }
      VoicePlayer.shared.speak(.treatBoxGot)
      try? await Task.sleep(for: .seconds(UITesting.seconds(0.9, uiTesting: 0.05)))
      if !reduceMotion { SoundPlayer.shared.play(.confetti) }
      showsButtons = true
    }
  }
}
