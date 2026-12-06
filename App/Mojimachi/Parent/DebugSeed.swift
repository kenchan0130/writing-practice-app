#if DEBUG
  import Foundation
  import RecordKit

  /// 確かめ用の学習記録（`-seedSamples YES`）。お手本の線を少しずらして、書いた線の代わりにする。
  enum DebugSeed {
    /// 子が2人いる状態にする（保護者用の画面の、子を選ぶメニューの確かめ用。`-seedChildren YES`）。
    /// 使っている子は「ゆうと」、もう1人は「はな」（判定は「きっちり」、主人公は「ひら」）。
    static func children() {
      let store = ProgressStore.shared
      guard store.profiles.profiles.count < 2, var first = store.currentProfile else { return }
      first.name = "ゆうと"
      first.honorific = .kun
      store.updateProfile(first)
      let hana = Profile(name: "はな", honorific: .chan, face: ProgressStore.faces[1])
      guard store.addProfile(hana) else { return }
      store.setSetting(of: hana.id) {
        $0.judgePreset = "kicchiri"
        $0.mainCharacter = "hira"
      }
    }

    /// きょうの字を `count` 字と、きのうの1字を足す（ホームの確かめ用。`-seedRecords N`）。
    static func today(count: Int) {
      let store = ProgressStore.shared
      let now = Date()
      let chars = Array("あいうえおかきくけこ")
      for (i, char) in chars.prefix(count).enumerated() {
        // 書き終えた字（④に合格）。時間は少し前から（あけた箱の「あけた時」より前になるように）。
        store.record(
          CharacterRecord(
            date: now.addingTimeInterval(Double(i - count - 5)),
            characterID: "hira.\(String(char.unicodeScalars.first!.value, radix: 16))",
            stage: .jibunde, passed: true))
      }
      store.record(
        CharacterRecord(
          date: now.addingTimeInterval(-86_400), characterID: "hira.3055", stage: .nazoru,
          passed: true))
    }

    /// 育ちの確かめ用（`-seedGrowth YES`）。あ行・か行は「はな」、さ行は「つぼみ」、た行は「め」。
    static func growth() {
      let store = ProgressStore.shared
      // きょうの字にしない（ホームに おたのしみ ボックスが出て、確かめをじゃましないように）。
      let now = Date().addingTimeInterval(-2 * 86_400)
      func id(_ char: Character) -> String {
        "hira.\(String(char.unicodeScalars.first!.value, radix: 16))"
      }
      for char in "あいうえおかきくけこ" {
        store.record(
          CharacterRecord(date: now, characterID: id(char), stage: .jibunde, passed: true))
      }
      for char in "さしすせそ" {
        store.record(
          CharacterRecord(date: now, characterID: id(char), stage: .nazoru, passed: true))
      }
      for char in "たちつてと" {
        store.record(
          CharacterRecord(date: now, characterID: id(char), stage: .nazoru, passed: false))
      }
    }

    /// ずかんともじから さがすの確かめ用（`-seedZukan YES`）。ことばを書いた回数がちがう数語と、書けた字を入れる。
    static func zukan() {
      let store = ProgressStore.shared
      guard store.log.words.isEmpty else { return }
      // きょうの字にしない（ホームに おたのしみ ボックスが出ないように）。
      let now = Date().addingTimeInterval(-2 * 86_400)
      let counts = [
        "いぬ": 3, "ぞう": 4, "くるま": 2, "きりん": 1, "ねこ": 1, "りんご": 2, "ほし": 1, "うま": 3,
      ]
      for (word, count) in counts.sorted(by: { $0.key < $1.key }) {
        for index in 0..<count {
          store.record(WordRecord(date: now.addingTimeInterval(Double(index)), word: word))
        }
      }
      for char in "あいうえおかきくこさしすたつなんを" {
        store.record(
          CharacterRecord(
            date: now,
            characterID: "hira.\(String(char.unicodeScalars.first!.value, radix: 16))",
            stage: .nazoru, passed: true))
      }
    }

    /// ほかの `-seed…` より先に動かす（あとから足すものは、ここで入れた記録に重ねる）。
    static func records() {
      let store = ProgressStore.shared
      guard store.log.characters.isEmpty else { return }
      let now = Date()
      func lines(_ char: Character, wobble: Double) -> [[[Double]]]? {
        PackLibrary.hiragana(char)?.strokes.enumerated().map { s, stroke in
          stroke.centerlinePoints().enumerated().map { i, p in
            [p.x + wobble * sin(Double(i) * 0.7 + Double(s)), p.y + wobble * cos(Double(i) * 0.5)]
          }
        }
      }
      func id(_ char: Character) -> String {
        "hira.\(String(char.unicodeScalars.first!.value, radix: 16))"
      }
      for (offset, char) in "そりくるまふねてんし".enumerated() {
        let day = now.addingTimeInterval(Double(offset - 10) * 86_400)
        store.record(
          CharacterRecord(
            date: day, characterID: id(char), stage: .nazoru, passed: true,
            strokes: lines(char, wobble: 30)))
        if offset % 2 == 0 {
          store.record(
            CharacterRecord(
              date: day.addingTimeInterval(3_600), characterID: id(char), stage: .jibunde,
              passed: true, strokes: lines(char, wobble: 8)))
        }
      }
      for hour in 0..<3 {
        store.record(
          CharacterRecord(
            date: now.addingTimeInterval(Double(hour - 3) * 3_600), characterID: id("き"),
            stage: .jibunde, passed: false, reasons: hour == 2 ? [.mirrored] : [.order],
            strokes: lines("き", wobble: 20)))
      }
      store.record(WordRecord(date: now, word: "くるま"))
    }
  }
#endif
