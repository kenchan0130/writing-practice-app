import PracticeKit
import SwiftUI

/// おもちゃばこの中身（D74・D185）。入りきらなかった物が並び、押すと、出ている物と入れ替わって出てくる。
/// 手に入れた物は消えない。数字やエラーは出さない（D117）。
struct ToyBoxPanel: View {
  /// 中の物（出していた時間が新しい順）。
  var objects: [PlacedObject]
  var onTakeOut: (PlacedObject) -> Void

  // 物が増えても見やすく押しやすいよう、大きな カードにする（D222）。
  private let columns = [GridItem(.adaptive(minimum: 168, maximum: 210), spacing: 20)]

  var body: some View {
    VStack(spacing: 20) {
      HStack(spacing: 16) {
        Image("part-omochabako")
          .resizable()
          .scaledToFit()
          .frame(width: 72, height: 72)
          .accessibilityHidden(true)
        Text("おもちゃばこ")
          .font(.ui(36, bold: true))
          .foregroundStyle(Theme.ink)
          .accessibilityIdentifier("toyBoxTitle")
      }
      if objects.isEmpty {
        VStack(spacing: 12) {
          MainCharacterArt(character: ProgressStore.shared.mainCharacter, size: 120)
          Text("いまは からっぽだよ")
            .font(.ui(30, bold: true))
            .foregroundStyle(Theme.ink)
            .accessibilityIdentifier("toyBoxEmpty")
        }
        .padding(.vertical, 12)
      } else {
        Text("だしたい ものを おしてね")
          .font(.ui(26, bold: true))
          .foregroundStyle(Theme.inkSoft)
        ScrollView {
          LazyVGrid(columns: columns, spacing: 20) {
            ForEach(objects) { object in
              Button {
                onTakeOut(object)
              } label: {
                VStack(spacing: 4) {
                  Image(WordArt.assetName(for: object.word))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 124, height: 124)
                  Text(object.word)
                    .font(.learning(28))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 180)
                .background(.white, in: .rect(cornerRadius: Theme.Radius.card))
                .softShadow()
              }
              .buttonStyle(.childPress)
              .accessibilityLabel("\(object.word)を だす")
              .accessibilityIdentifier("toyBoxItem-\(object.word)")
            }
          }
          .padding(10)
          .padding(.trailing, ChildScrollBar.width + 8)
        }
        .childScrollBar()
        // 中身が少ないときは、低くする（4列として数える）。多いときは、画面の 6割まで。
        .frame(height: min(CGFloat((objects.count + 3) / 4) * 200 + 20, 620))
      }
    }
  }
}

/// おもちゃばこのボタン（絵。押せる部分は 104pt 角より大きい。D101）。
struct ToyBoxButton: View {
  var action: () -> Void

  var body: some View {
    Button {
      action()
    } label: {
      Image("part-omochabako")
        .resizable()
        .scaledToFit()
        .frame(width: 84, height: 84)
        .frame(width: 116, height: 116)
        .glassEffect(
          .regular.tint(.white.opacity(0.6)), in: .rect(cornerRadius: Theme.Radius.medium)
        )
        .contentShape(.rect)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("おもちゃばこ")
    .accessibilityIdentifier("toyBoxButton")
  }
}

@MainActor
enum ToyBoxPresenter {
  /// おもちゃばこを開く。物を出すと、すぐ閉じて、まち（いえ）に出るのが見える。
  static func show(groups: [ShelfGroup]) {
    let store = ProgressStore.shared
    // 閉じるのは、右上の「×」・後ろを押す・下へ払う（D216）。
    PopPresenter.shared.show(
      id: "toyBox", dismissesOnBackdrop: true, closeIdentifier: "toyBoxClose", maxWidth: 940
    ) {
      ToyBoxPanel(
        objects: store.board.boxed(groups),
        onTakeOut: { object in
          store.takeOut(object.id)
          PopPresenter.shared.dismiss(id: "toyBox")
          VoicePlayer.shared.speak(object.word)
        })
    }
  }
}
