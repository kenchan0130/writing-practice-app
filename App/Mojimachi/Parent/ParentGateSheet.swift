import ComposableArchitecture
import ParentGateKit
import SwiftUI

/// 保護者用の確認（D49・D64）。数字で書いた九九のかけ算に答える（D226）。
/// 標準のシートの中の、設定アプリと同じ作りの画面（D217）。しくみは変えない。
struct ParentGateSheet: View {
  let store: StoreOf<ParentGateFeature>
  var onPassed: () -> Void
  var onCancel: () -> Void

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 20) {
          Text(question)
            .font(.title3.weight(.semibold))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(question)
          answerDisplay
          Text(store.message ?? " ")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(minHeight: 20)
          keypad
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .modifier(ShakeEffect(progress: CGFloat(store.wrongCount)))
        .animation(.linear(duration: 0.45), value: store.wrongCount)
      }
      .scrollBounceBehavior(.basedOnSize)
      .background(Color(.systemGroupedBackground))
      .navigationTitle("保護者の方へ")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("キャンセル", role: .cancel) { store.send(.cancelTapped) }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("OK") { store.send(.keyPressed("OK")) }
            .disabled(store.input.isEmpty)
        }
      }
    }
    .tint(Theme.accent)
    .sensoryFeedback(.error, trigger: store.wrongCount)
    .sensoryFeedback(.success, trigger: store.outcome) { _, new in new == .passed }
    .onAppear { store.send(.opened) }
    .onChange(of: store.outcome) { _, outcome in
      switch outcome {
      case .passed: onPassed()
      case .cancelled: onCancel()
      case nil: break
      }
    }
  }

  /// 問題の文。英語の画面では英語の数の言葉で出す（D186）。
  private var question: String {
    AppLanguage.isEnglish ? store.gate.question.english : store.gate.question.japanese
  }

  /// 答えの表示。空のときは、うすい「?」を出す。
  private var answerDisplay: some View {
    ZStack {
      if store.input.isEmpty {
        Text("?").foregroundStyle(.tertiary)
      } else {
        Text(store.input)
      }
    }
    .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
    .frame(minWidth: 160, minHeight: 64)
    .padding(.horizontal, 24)
    .background(.background, in: .rect(cornerRadius: 16))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(store.input.isEmpty ? String(localized: "答え、まだ入っていません") : store.input)
    .accessibilityIdentifier("gateAnswer")
  }

  /// パスコードの画面のような、丸い 3×4 のキー。左下は空き、右下は1字消す。
  private var keypad: some View {
    let rows: [[String?]] = [
      ["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [nil, "0", "消す"],
    ]
    return VStack(spacing: 14) {
      ForEach(rows, id: \.self) { row in
        HStack(spacing: 18) {
          ForEach(row, id: \.self) { key in
            if let key {
              keyButton(key)
            } else {
              Color.clear.frame(width: 76, height: 76)
            }
          }
        }
      }
    }
  }

  @ViewBuilder
  private func keyButton(_ key: String) -> some View {
    if key == "消す" {
      Button {
        store.send(.keyPressed(key))
      } label: {
        Image(systemName: "delete.left")
          .font(.title2)
          .frame(width: 76, height: 76)
          .contentShape(.circle)
      }
      .buttonStyle(GateKeyStyle(filled: false))
      .accessibilityLabel(Text("消す"))
      .disabled(store.input.isEmpty)
    } else {
      Button {
        store.send(.keyPressed(key))
      } label: {
        Text(key)
          .font(.system(size: 34, weight: .regular, design: .rounded))
          .frame(width: 76, height: 76)
      }
      .buttonStyle(GateKeyStyle(filled: true))
    }
  }
}

/// 丸いキー。押している間は色が変わり、少しへこむ。
private struct GateKeyStyle: ButtonStyle {
  var filled: Bool

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(configuration.isPressed && filled ? Color.white : Color.primary)
      .background {
        if filled {
          Circle().fill(configuration.isPressed ? Theme.accent : Color(.secondarySystemFill))
        } else if configuration.isPressed {
          Circle().fill(Color(.tertiarySystemFill))
        }
      }
      .scaleEffect(configuration.isPressed ? 0.94 : 1)
      .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
  }
}

/// まちがえたときの横ゆれ。
private struct ShakeEffect: GeometryEffect {
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  func effectValue(size: CGSize) -> ProjectionTransform {
    ProjectionTransform(CGAffineTransform(translationX: 10 * sin(progress * .pi * 6), y: 0))
  }
}
