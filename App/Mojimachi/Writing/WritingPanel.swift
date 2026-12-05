import ContentModel
import RecordKit
import SwiftUI

/// 書く場所の横のパネル（D154）。字の前後の矢印「＜ あ ＞」、その行の字の小さな表、キャラクターとひとこと。
/// 横向きでは縦に並べて書く手と反対の側に、縦向きでは書く場所の上に横に並べる。
struct WritingPanel: View {
  var model: WritingModel
  var vertical: Bool
  /// 鍵のかかった字を押したとき（やさしく知らせる。D3・D150）。
  var onLockedTap: () -> Void

  /// 表の字の押せる大きさ（1.5cm 角以上。D125）。
  private static let cell: CGFloat = 80

  var body: some View {
    Group {
      if vertical {
        ScrollView(.vertical, showsIndicators: false) {
          VStack(spacing: 16) {
            arrows
            rowTable(columns: 3)
            LetterActions(model: model, withPen: true)
            WritingHelper(model: model, vertical: true)
          }
          .padding(.vertical, 4)
        }
        .frame(width: 372)
        // 左上の「←」（ContentView が重ねる）の下から始める（D210）。
        .padding(.top, 116)
      } else {
        // 縦向き: 1段に並べて、書く場所を広く残す。字が多い行は横に送る。
        HStack(spacing: 16) {
          arrows
          ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
              rowTable(columns: 9)
            }
            .clipped()
            .onAppear { if let char = model.currentChar { proxy.scrollTo(char, anchor: .leading) } }
            .onChange(of: model.currentChar) { _, char in
              if let char { withAnimation { proxy.scrollTo(char, anchor: .leading) } }
            }
          }
        }
      }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, vertical ? 12 : 0)
    .background(Color.white.opacity(0.6), in: .rect(cornerRadius: Theme.Radius.card))
  }

  // MARK: - 矢印

  /// 「＜ あ ＞」。押せる部分は 104pt 角。
  private var arrows: some View {
    HStack(spacing: 4) {
      arrowButton("chevron.left", label: "まえの もじ") { model.previousCharacter() }
      Text(String(model.currentChar ?? " "))
        .font(.learning(64))
        .foregroundStyle(Theme.ink)
        .frame(minWidth: 72)
        .accessibilityIdentifier("panelChar")
      arrowButton("chevron.right", label: "つぎの もじ") { model.nextCharacter() }
    }
    .opacity(model.hasNeighbors ? 1 : 0.4)
    .disabled(!model.hasNeighbors)
  }

  private func arrowButton(
    _ symbol: String, label: LocalizedStringKey, action: @escaping () -> Void
  )
    -> some View
  {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.system(size: 34, weight: .bold))
        .foregroundStyle(.white)
        .frame(width: 104, height: 104)
        .background(Theme.accent, in: .rect(cornerRadius: Theme.Radius.cell + 8))
        .softShadow()
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }

  // MARK: - 行の表

  @ViewBuilder
  private func rowTable(columns: Int) -> some View {
    if let row = model.currentRow {
      let count = vertical ? columns : min(row.characters.count, columns)
      LazyVGrid(
        columns: Array(repeating: GridItem(.fixed(Self.cell), spacing: 8), count: count),
        spacing: 8
      ) {
        ForEach(row.characters, id: \.self) { char in
          RowCell(
            char: char, locked: model.isLocked(char),
            current: char == model.currentChar, size: Self.cell
          ) {
            if model.isLocked(char) { onLockedTap() } else { model.jump(to: char) }
          }
          .id(char)
        }
      }
    }
  }

}

/// 「きく」（字をもう一度言う）と「みる」（書き順をもう一度見せる）の大きなボタン（D209・D211）。
/// 声は、ここを押したときだけ（ほかは、字が出たときの1回）。押せる部分は 104pt 角。
struct LetterActions: View {
  var model: WritingModel
  /// 横向きのパネルでは、ペンの色のボタンも同じ段に並べる。
  var withPen = false

  var body: some View {
    HStack(spacing: 12) {
      SquareActionButton(symbol: "speaker.wave.3.fill", title: "きく", color: Theme.blue) {
        model.announceLetter()
      }
      .accessibilityIdentifier("speakButton")
      SquareActionButton(
        symbol: "eye.fill", title: "みる", color: Theme.green, enabled: model.canWatch
      ) {
        model.watch()
      }
      .accessibilityIdentifier("watchButton")
      if withPen { PenButton() }
    }
  }
}

/// 絵と短いひらがなの、104pt 角のボタン。
struct SquareActionButton: View {
  var symbol: String
  var title: LocalizedStringKey
  var color: Color
  /// false のときは、押せず、うすく見せる。
  var enabled = true
  var action: () -> Void

  var body: some View {
    Button {
      SoundPlayer.shared.play(.tap)
      action()
    } label: {
      VStack(spacing: 4) {
        Image(systemName: symbol).font(.system(size: 36, weight: .bold))
        Text(title).font(.ui(22, bold: true))
      }
      .foregroundStyle(.white)
      .frame(width: 104, height: 104)
      .background(color, in: .rect(cornerRadius: Theme.Radius.button))
      .softShadow()
    }
    .buttonStyle(.plain)
    .disabled(!enabled)
    .opacity(enabled ? 1 : 0.45)
  }
}

/// 書く場所にくっつけて置く道具の帯（D210）。いまの字にだけ効くボタンを、同じ見た目で並べる。
/// 色は付けない（白地・茶色の字）。目立たせる色は、押してほしいボタン1つだけ。
struct ToolStrip<Content: View>: View {
  var vertical: Bool
  @ViewBuilder var content: () -> Content

  var body: some View {
    let layout =
      vertical ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    layout { content() }
      .padding(6)
      .background(Color.white.opacity(0.55), in: .rect(cornerRadius: Theme.Radius.button))
  }
}

/// 道具の帯のボタン。絵が先、短いひらがなを添える。104pt 以上。
/// `outline` は、もっと広い範囲に効く（ことば全部）ことを、控えめな縁だけで見せる。
struct ToolStripButton: View {
  var title: LocalizedStringKey
  var systemImage: String
  var outline = false
  var action: () -> Void

  var body: some View {
    Button {
      SoundPlayer.shared.play(.tap)
      action()
    } label: {
      VStack(spacing: 4) {
        Image(systemName: systemImage).font(.system(size: 30, weight: .bold))
        Text(title).font(.ui(20, bold: true)).lineLimit(2).multilineTextAlignment(.center)
      }
      .foregroundStyle(Theme.ink)
      .padding(.horizontal, 6)
      .frame(minWidth: 104, minHeight: 104)
      .background(outline ? Color.clear : Color.white.opacity(0.95), in: .rect(cornerRadius: 28))
      .overlay {
        RoundedRectangle(cornerRadius: 28)
          .stroke(Theme.inkSoft.opacity(outline ? 0.7 : 0.25), lineWidth: outline ? 3 : 2)
      }
    }
    .buttonStyle(.plain)
  }
}

/// 行の表の字1つ。
private struct RowCell: View {
  var char: Character
  var locked: Bool
  var current: Bool
  var size: CGFloat
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(String(char))
        .font(.learning(42))
        .foregroundStyle(locked ? Theme.inkSoft : Theme.ink)
        .frame(width: size, height: size)
        .background(Color.white.opacity(0.85), in: .rect(cornerRadius: Theme.Radius.cell))
        .overlay {
          if current {
            RoundedRectangle(cornerRadius: Theme.Radius.cell).stroke(Theme.accent, lineWidth: 5)
          }
        }
        .overlay(alignment: .topTrailing) {
          // 育ちの印（たね・め・つぼみ・はな）は、子どもの画面から外した（D215）。鍵だけ出す。
          if locked {
            Image(systemName: "lock.fill").font(.system(size: 16)).foregroundStyle(Theme.inkSoft)
              .padding(6)
          }
        }
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(String(char))
  }
}

/// キャラクター（絵はまだ仮。D134）とひとこと（D150）。
struct WritingHelper: View {
  var model: WritingModel
  var vertical: Bool

  var body: some View {
    Group {
      if vertical {
        VStack(spacing: 8) {
          mascot
          bubble
        }
      } else {
        HStack(spacing: 10) {
          mascot
          bubble
        }
      }
    }
    .accessibilityElement(children: .combine)
  }

  private var mascot: some View {
    MainCharacterArt(
      character: ProgressStore.shared.mainCharacter, size: vertical ? 96 : 68,
      pose: model.finishedRating != nil && !model.rescued ? .happy : .normal)
  }

  private var bubble: some View {
    Text(model.guidance)
      .font(.ui(vertical ? 22 : 24, bold: true))
      .foregroundStyle(Theme.ink)
      .multilineTextAlignment(.center)
      .padding(.horizontal, 14)
      .padding(.vertical, 8)
      .background(.white, in: .rect(cornerRadius: 20))
      .softShadow()
  }
}
