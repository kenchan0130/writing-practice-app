import ComposableArchitecture
import ContentModel
import EntitlementKit
import PracticeKit
import SoundKit
import SwiftUI

/// しりとりの画面（D35・D45・D70。§3.10）。主人公が絵カードを出して「これ！」と言い、
/// 案内役がことばを読む（D57）。子どもは3枚の候補から選んで、ことばを書く。
struct ShiritoriView: View {
  let store: StoreOf<ShiritoriFeature>
  var character: MainCharacter
  var pool: ShiritoriPool
  /// 選んだことばを書く画面へ。
  var onWrite: (String) -> Void
  /// 鍵のかかった候補を押した（影絵。「おねがい」の画面を出す。D3・D160）。
  var onLocked: (LockTarget) -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var round: ShiritoriRound { store.round }

  var body: some View {
    GeometryReader { proxy in
      let wide = proxy.size.width > 900
      let portrait = proxy.size.height > proxy.size.width
      // 縦向きは、キャラクターを大きくする。
      let heroSize: CGFloat = portrait ? (wide ? 320 : 250) : (wide ? 240 : 190)
      ScrollView {
        VStack(spacing: 28) {
          HStack(alignment: .center, spacing: 8) {
            MainCharacterArt(character: character, size: heroSize, pose: pose)
            speech
          }
          // 吹き出しの言葉や有る無しが変わっても、下の候補やボタンが動かないよう、高さを固定する。
          .frame(height: heroSize)
          .frame(maxWidth: .infinity, alignment: .leading)
          // 左上の「←」（ContentView が重ねる）の右に、キャラクターを置く。吹き出しはキャラクターから。
          .padding(.leading, BackButton.slot)
          // 縦向きで下が空かないよう、番の板は あいだの まん中に、つながりは下に置く。
          Spacer(minLength: 0)
          if round.isOver {
            endPanel
          } else {
            turnPanel(width: proxy.size.width)
          }
          Spacer(minLength: 0)
          chain
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
      }
      .childScrollBar()
    }
    .overlay { if round.outcome == .characterGaveUp { WinConfetti() } }
    .overlay { CaptionBubble(onScreen: onScreenLines) }
    .onAppear { store.send(.appeared(pool)) }
    // 番が進むたびに、声を順に言う（取り消されたらそこで止まる）。
    .task(id: store.turn) { await speak() }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("shiritoriBoard")
  }

  // MARK: - 見た目

  private var pose: CharacterPose {
    switch round.outcome {
    case .characterGaveUp?: .happy
    case .finished?: .wave
    case nil: .normal
    }
  }

  /// 主人公の吹き出し。出したことばの絵カード、または おわりのひとこと。
  @ViewBuilder
  private var speech: some View {
    switch round.outcome {
    case .characterGaveUp?:
      bubble(popKey: VoiceLine.shiritoriGiveUp.text) {
        Text(VoiceLine.shiritoriGiveUp.text).font(.ui(40, bold: true))
      }
    case .finished?:
      bubble(popKey: VoiceLine.shiritoriEnd.text) {
        Text(VoiceLine.shiritoriEnd.text).font(.ui(34, bold: true))
      }
    case nil:
      if let word = round.characterWord {
        bubble(popKey: word) {
          HStack(spacing: 16) {
            Image(WordArt.assetName(for: word)).resizable().scaledToFit()
              .frame(width: 120, height: 120)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
              Text(VoiceLine.shiritoriKore.text).font(.ui(30, bold: true))
              Text(word).font(.learning(52))
            }
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(character.name)の ことば \(word)")
        .accessibilityIdentifier("shiritoriCharacterWord")
      }
    }
  }

  /// 画面に出ている文。同じ字幕は出さない（D216）。
  private var onScreenLines: [String] {
    [
      VoiceLine.shiritoriGiveUp.text, VoiceLine.shiritoriEnd.text, VoiceLine.shiritoriKore.text,
      VoiceLine.shiritoriYourTurn.text, VoiceLine.shiritoriWin.text,
    ] + (round.characterWord.map { [$0] } ?? [])
  }

  /// キャラクターの吹き出し（しっぽはキャラクターのほうへ。D216）。
  private func bubble<Content: View>(
    popKey: String, @ViewBuilder _ content: @escaping () -> Content
  ) -> some View {
    SpeechBubble(tail: .left, tilt: -1, popKey: popKey, verticalPadding: 20) {
      content().multilineTextAlignment(.leading)
    }
    .frame(minHeight: 104)
  }

  /// 子どもの番: 3枚の候補。
  private func turnPanel(width: CGFloat) -> some View {
    let cardWidth = min(340, (width - 64 - 40) / 3)
    return VStack(spacing: 20) {
      Text(VoiceLine.shiritoriYourTurn.text)
        .font(.ui(34, bold: true))
        .foregroundStyle(Theme.ink)
        .accessibilityAddTraits(.isHeader)
      HStack(spacing: 20) {
        ForEach(round.cards) { card in
          ShiritoriCard(word: card, width: cardWidth) { pick(card) }
        }
      }
    }
  }

  /// 終わったあと: 「もういっかい」。
  private var endPanel: some View {
    VStack(spacing: 28) {
      if round.outcome == .characterGaveUp {
        HStack(spacing: 10) {
          ForEach(0..<3, id: \.self) { _ in
            Image(systemName: "star.fill").font(.system(size: 64)).foregroundStyle(Theme.yellow)
          }
        }
        .accessibilityHidden(true)
        Text(VoiceLine.shiritoriWin.text)
          .font(.ui(48, bold: true)).foregroundStyle(Theme.ink)
      }
      Button {
        store.send(.newRound)
      } label: {
        Label("もういっかい", systemImage: "arrow.counterclockwise")
          .font(.ui(34, bold: true))
      }
      .buttonStyle(PillButtonStyle(color: Theme.accent, minWidth: 280))
      .accessibilityIdentifier("shiritoriAgain")
    }
  }

  /// ここまでのつながり。ことばが書けるたびに、絵が1つずつ足されて、鎖のように伸びる（D220。星はやめた）。
  @ViewBuilder
  private var chain: some View {
    if !round.turns.isEmpty {
      let words = round.turns.map(\.word)
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          ForEach(Array(round.turns.enumerated()), id: \.offset) { index, turn in
            if index > 0 {
              Image(systemName: "link").font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
                .transition(.scale.combined(with: .opacity))
            }
            VStack(spacing: 2) {
              Image(WordArt.assetName(for: turn.word)).resizable().scaledToFit()
                .frame(width: 84, height: 84)
              Text(turn.word).font(.learning(24)).foregroundStyle(Theme.ink)
            }
            .padding(10)
            .background(
              PlaceStyle.color(forWord: turn.word).opacity(turn.speaker == .child ? 1 : 0.55),
              in: .rect(cornerRadius: Theme.Radius.small)
            )
            .transition(.scale.combined(with: .opacity))
          }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .animation(Motion.pop, value: round.turns.count)
      }
      .scrollClipDisabled()
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(words.joined(separator: "、"))
      .accessibilityIdentifier("shiritoriHistory")
    }
  }

  // MARK: - 動き

  private func pick(_ card: ShiritoriWord) {
    if card.isLocked,
      let lock = WordAccess.lockTarget(
        of: card.text, entitlements: PurchaseStore.shared.entitlements)
    {
      onLocked(lock)
      return
    }
    store.send(.picked(card.text))
    onWrite(card.text)
  }

  /// 番ごとの声。主人公の決まったせりふと、案内役のことばの読み（D57）。
  private func speak() async {
    guard store.started else { return }
    var lines: [String] = []
    switch round.outcome {
    case .characterGaveUp?:
      lines = [VoiceLine.shiritoriGiveUp.text, VoiceLine.shiritoriWin.text]
    case .finished?:
      lines = [VoiceLine.shiritoriEnd.text]
    case nil:
      if round.turns.count == 1 { lines.append(VoiceLine.shiritoriStart.text) }
      if let word = round.characterWord {
        lines += [VoiceLine.shiritoriKore.text, word]
      }
      lines.append(VoiceLine.shiritoriYourTurn.text)
    }
    await VoicePlayer.shared.speak(sequence: lines)
  }
}

/// 候補の絵カード（押せる大きさは 104pt をこえる。D101）。鍵のかかったことばは影絵で、押すと「おねがい」（D3）。
private struct ShiritoriCard: View {
  var word: ShiritoriWord
  var width: CGFloat
  var action: () -> Void

  var body: some View {
    Button {
      action()
    } label: {
      VStack(spacing: 8) {
        Image(WordArt.assetName(for: word.text)).resizable().scaledToFit()
          .padding(.horizontal, 10)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .saturation(word.isLocked ? 0.45 : 1)
          .opacity(word.isLocked ? 0.62 : 1)
          .accessibilityHidden(true)
        Group {
          if word.isLocked {
            LockMark(size: 36)
          } else {
            Text(word.text)
              .font(.learning(40))
              .foregroundStyle(Theme.ink)
              .lineLimit(1)
              .minimumScaleFactor(0.5)
          }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 60)
        .background(.white.opacity(0.9), in: .capsule)
        .padding(.horizontal, 10)
        .padding(.bottom, 14)
      }
      .padding(.top, 14)
      .frame(width: width, height: width * 1.05)
      .background(PlaceStyle.color(forWord: word.text), in: .rect(cornerRadius: Theme.Radius.card))
      .overlay {
        RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(.white.opacity(0.8), lineWidth: 5)
      }
      .softShadow()
    }
    .buttonStyle(.childPress)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(word.isLocked ? "かぎの かかった ことば" : word.text)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("shiritoriCard")
  }
}

/// 子どもの勝ちの大きな演出（紙ふぶきを、何度かくりかえし降らせる。D70）。
private struct WinConfetti: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var started = Date()

  var body: some View {
    if !reduceMotion {
      TimelineView(.animation(paused: UITesting.isOn)) { timeline in
        let t = timeline.date.timeIntervalSince(started)
        // 1.6秒で降り終わる紙ふぶきを、3回くりかえす。
        if t < 5.4 {
          Confetti(time: t.truncatingRemainder(dividingBy: 1.8))
        }
      }
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }
}
