import Testing

@testable import ParentGateKit

@Suite("保護者用の確認")
struct ParentGateTests {
  @Test("問題はいつも 九九の 3〜9 × 3〜9（D224）")
  func questionRange() {
    for value in stride(from: 0.0, to: 1.0, by: 0.01) {
      let q = GateQuestion.make(random: { value })
      #expect((3...9).contains(q.left))
      #expect((3...9).contains(q.right))
    }
    #expect(GateQuestion.make(random: { 0.999_999 }).left == 9)
  }

  @Test("問題文の例")
  func questionText() {
    let q = GateQuestion(left: 7, right: 9)
    #expect(q.japanese == "7 × 9 の答えを入力してください")
    #expect(q.english == "Enter the answer to 7 × 9")
    #expect(q.answer == 63)
  }

  @Test("正しく答えると通り、5分間有効（D49）")
  func passAndExpire() {
    var gate = ParentGate(random: { 0.25 })
    let answer = gate.question.answer
    #expect(gate.answer(answer, at: 100) == .passed)
    // 答えが合っただけでは、まだ開かない（iPad の確認の前に開かないように。D193）。
    #expect(!gate.isOpen(at: 100))
    gate.open(at: 100)
    #expect(gate.isOpen(at: 100 + 299))
    #expect(!gate.isOpen(at: 100 + 300))
  }

  @Test("操作すると有効な時間が延び、閉じると切れる")
  func touchAndClose() {
    var gate = ParentGate(random: { 0.5 })
    _ = gate.answer(gate.question.answer, at: 0)
    gate.open(at: 0)
    gate.touch(at: 200)
    #expect(gate.isOpen(at: 450))
    gate.close()
    #expect(!gate.isOpen(at: 451))
  }

  @Test("3回まちがえると30秒待つ（D49）")
  func lockout() {
    var gate = ParentGate(random: { 0.1 })
    #expect(gate.answer(-1, at: 0) == .wrong(remaining: 2))
    #expect(gate.answer(-1, at: 1) == .wrong(remaining: 1))
    #expect(gate.answer(-1, at: 2) == .locked(until: 32))
    let correct = gate.question.answer
    #expect(gate.answer(correct, at: 10) == .locked(until: 32))
    #expect(gate.answer(correct, at: 33) == .passed)
  }
}
