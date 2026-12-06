import JudgeKit
import PracticeKit
import SwiftUI

/// 1字の練習の道（D232）。みる → なぞる → うすく → じぶんで の4つの石と、いちばん先の花（ゴール）。
/// キャラクターは、いまの石に立つ。終えた石には赤ペンの印が付く。
/// なぞる = まる、うすく = にじゅうまる、じぶんで = はなまる（どこまで進めたかを見せる。点数ではない）。
struct StepPath: View {
  var model: WritingModel
  /// 横向きのパネル用（石を丸くして、名前を下に出す）。縦向きは、名前を石の中に入れて低くする。
  var vertical: Bool

  private static let titles = ["みる", "なぞる", "うすく", "じぶんで"]
  /// 石の番号 → その石を終えたときの赤ペンの印。みるは、ふつうの ✓。
  private static let ratings: [Rating?] = [nil, .maru, .nijumaru, .hanamaru]

  var body: some View {
    HStack(spacing: vertical ? 4 : 6) {
      ForEach(0..<4, id: \.self) { index in
        stone(index)
        if index < 3 { connector(after: index) }
      }
      connector(after: 3)
      flower
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("stepPath")
  }

  private func state(_ index: Int) -> StoneState {
    if index < model.completedStones { return .done }
    return model.currentStone == index ? .current : .ahead
  }

  private func stone(_ index: Int) -> some View {
    let state = state(index)
    let title = Self.titles[index]
    return Group {
      if vertical {
        VStack(spacing: 2) {
          circle(index, state: state, size: 48)
          Text(title).font(.ui(15, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(state == .ahead ? Theme.inkSoft : Theme.ink)
        }
      } else {
        HStack(spacing: 6) {
          circle(index, state: state, size: 40)
          Text(title).font(.ui(20, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(state == .ahead ? Theme.inkSoft : Theme.ink)
        }
        .padding(.horizontal, 8)
        .frame(height: 48)
        .background(
          state == .current ? Theme.accent.opacity(0.25) : Color.white.opacity(0.7),
          in: .capsule
        )
        .overlay {
          if state == .current { Capsule().stroke(Theme.accent, lineWidth: 3) }
        }
      }
    }
    .frame(maxWidth: vertical ? 64 : nil)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(title)
    .accessibilityValue(Self.value(state))
    .accessibilityIdentifier("stone\(index)")
  }

  /// 石の丸。いま = キャラクター、終えた = 赤ペンの印、まだ = うすい石。
  private func circle(_ index: Int, state: StoneState, size: CGFloat) -> some View {
    ZStack {
      Circle().fill(state == .ahead ? Theme.inkSoft.opacity(0.18) : Color.white)
      switch state {
      case .current:
        MainCharacterArt(
          character: ProgressStore.shared.mainCharacter, size: size * 0.9, pose: .normal)
      case .done:
        if let rating = Self.ratings[index] {
          RedPenMark(rating: rating, t: 10, side: size).scaleEffect(1.15)
        } else {
          Image(systemName: "checkmark").font(.system(size: size * 0.45, weight: .heavy))
            .foregroundStyle(Theme.red)
        }
      case .ahead:
        EmptyView()
      }
    }
    .frame(width: size, height: size)
    .overlay {
      Circle().stroke(state == .current ? Theme.accent : Theme.inkSoft.opacity(0.25), lineWidth: 3)
    }
  }

  private func connector(after index: Int) -> some View {
    Capsule()
      .fill(index < model.completedStones ? Theme.red.opacity(0.5) : Theme.inkSoft.opacity(0.25))
      .frame(width: vertical ? 6 : 10, height: 4)
      .frame(maxWidth: vertical ? 8 : 14)
  }

  /// いちばん先の花。はなまるを もらうと、ひらく（色がつく）。
  private var flower: some View {
    let bloomed = model.completedStones >= 4
    return ZStack {
      ForEach(0..<5, id: \.self) { petal in
        Circle()
          .fill(bloomed ? Theme.pink : Theme.inkSoft.opacity(0.2))
          .frame(width: 18, height: 18)
          .offset(y: -13)
          .rotationEffect(.degrees(Double(petal) * 72))
      }
      Circle().fill(bloomed ? Theme.yellow : Theme.inkSoft.opacity(0.3)).frame(
        width: 16, height: 16)
    }
    .frame(width: 48, height: 48)
    .padding(.bottom, vertical ? 18 : 0)
    .scaleEffect(bloomed ? 1.15 : 1)
    .animation(Motion.gentle, value: bloomed)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("はな")
    .accessibilityValue(bloomed ? "さいた" : "まだ")
    .accessibilityIdentifier("goalFlower")
  }

  fileprivate enum StoneState { case done, current, ahead }

  private static func value(_ state: StoneState) -> String {
    switch state {
    case .done: "おわった"
    case .current: "いま"
    case .ahead: "まだ"
    }
  }
}
