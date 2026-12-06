import Foundation

/// 声で言う文のうち、文字で決まっているもの（D162）。画面の文字が変わらないので、ここにまとめる。
/// 字のデータから作る読み（1字・ことば）は、`VoiceManifest` が文字から探す。
public enum VoiceLine: String, CaseIterable, Sendable {
  case onboardingWho
  case onboardingLike
  case onboardingDone
  case onboardingHello
  /// 鍵のかかった字を触ったとき。
  case locked
  /// 鍵のかかったことばを触ったとき（D223）。
  case lockedWord
  /// しりとりを始めるとき（キャラクター。D57）。
  case shiritoriStart
  /// キャラクターがことばを出すとき。続けて案内役がことばを読む（D57）。
  case shiritoriKore
  /// 子どもの番になったとき。
  case shiritoriYourTurn
  /// キャラクターが続けられなかったとき（子どもの勝ち。D70）。
  case shiritoriGiveUp
  /// 子どもが勝ったとき。
  case shiritoriWin
  /// 1回が終わったとき（D70）。
  case shiritoriEnd
  /// ずかんで、まだ書いていないことば（影絵）を触ったとき（D181）。
  case zukanHint
  /// もじから さがすで「ん」「を」を押したとき（D45・D181）。
  case noWordsN
  case noWordsWo
  /// おたのしみ ボックスを あける画面を開いたとき。
  case treatBoxOpen
  /// ステッカーが出たとき。
  case treatBoxGot
  /// 夜に まちを開いたとき（主人公が眠そうにする。§3.5）。
  case townSleepy
  /// おもちゃばこの入れ物を はじめて開いたとき（アプリを開いてから1回。D233）。
  case toyBoxOpen
  /// 入れ物を開いているあいだに、物をしまったとき（開いているあいだ1回。D233）。
  case toyBoxPut

  /// 「じぶんで」に入ったとき（D232）。
  case jibundeIntro
  /// 「じぶんで」に合格したとき（D232）。
  case jibundePass
  /// 書き順は合っているが、形がずれたとき（D232）。
  case jibundeShape
  /// 書き順がちがうとき（D232）。
  case jibundeOrder
  /// 向きがぎゃくのとき（D232）。
  case jibundeDirection
  /// 「じぶんで」を2回やり直しても合格できず、にじゅうまるで終えるとき（D232）。
  case jibundeExit

  public var text: String {
    switch self {
    case .onboardingWho: "だれと いっしょに かく？"
    case .onboardingLike: "なにが すき？"
    case .onboardingDone: "できたね！ まちに きたよ"
    case .onboardingHello: "こんにちは！ いっしょに かこうね"
    case .locked: "この もじで あそびたいときは、おとなのひとに おねがいしてね"
    case .lockedWord: "この ことばで あそびたいときは、おとなのひとに おねがいしてね"
    case .shiritoriStart: "しりとり しよう！"
    case .shiritoriKore: "これ！"
    case .shiritoriYourTurn: "つぎは どれに する？"
    case .shiritoriGiveUp: "うーん……まいった！"
    case .shiritoriWin: "すごい！ かったね！"
    case .shiritoriEnd: "きょうは ここまで！ たのしかったね"
    case .zukanHint: "かいて みよう"
    case .noWordsN: "『ん』から はじまる ことばは ないんだ"
    case .noWordsWo: "『を』は ことばの はじめには つかわないんだ"
    case .treatBoxOpen: "なにが でるかな？"
    case .treatBoxGot: "やったね！ ステッカーが でたよ！"
    case .townSleepy: "ふわあ…… ねむく なってきたね"
    case .jibundeIntro: "はなまるまで あと ひとつ！"
    case .jibundePass: "かきじゅん ばっちり！"
    case .jibundeShape: "じゅんばん あってるよ！ ここを もういちど みてみよう"
    case .jibundeOrder: "かたちは いいね！ こっちを さきに かいてみよう"
    case .jibundeDirection: "かたちは いいね！ こっちむきに かいてみよう"
    case .jibundeExit: "ここまで できたね！ はなまるは また こんど"
    case .toyBoxOpen: "おすと おもちゃばこに はいるよ"
    case .toyBoxPut: "また あそぼうね"
    }
  }
}

/// 声の文字から、声のファイル名（拡張子なし）を引く表（D162）。表は `Scripts/make_voices.py` が書く `voices.json`。
public struct VoiceManifest: Sendable, Equatable {
  /// 声を作ったエンジンの版。
  public let engine: String
  public let files: [String: String]

  public init(engine: String, files: [String: String]) {
    self.engine = engine
    self.files = files
  }

  private struct Payload: Decodable {
    let engine: String
    let files: [String: String]
  }

  public init(json: Data) throws {
    let payload = try JSONDecoder().decode(Payload.self, from: json)
    self.init(engine: payload.engine, files: payload.files)
  }

  /// 文字をそろえる: 前後の空白を除き、続く空白を1つにし、合成文字（が など）をひとつの形にする。
  public static func normalize(_ text: String) -> String {
    text.precomposedStringWithCanonicalMapping
      .split(whereSeparator: { $0.isWhitespace })
      .joined(separator: " ")
  }

  /// 文字の声のファイル名。なければ nil。
  public func fileName(for text: String) -> String? {
    files[Self.normalize(text)]
  }
}
