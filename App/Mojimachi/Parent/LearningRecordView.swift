import ContentModel
import EntitlementKit
import RecordKit
import SwiftUI

/// 保護者向けの学習記録（D25・§3.8・D217）。ほかの子との比較や平均は出さない（D24）。
/// 上に子の名前、数字の3タイル、地図は1つずつ切り替え、苦手な字・アルバムの順。
struct LearningRecordView: View {
  /// 見ている子（使っている子とは限らない。D227）。
  var profileID: UUID
  private let store = ProgressStore.shared
  private let purchases = PurchaseStore.shared
  /// 「購入を見る」を押したとき（保護者用の画面が購入の項目へ移す）。
  var onShowPurchase: () -> Void = {}
  @State private var replaying: ReplayItem?
  @State private var script: KanaScript = .hiragana

  /// ほかの子を見ているときに、保存先から読んだ記録。
  @State private var otherLog: (id: UUID, log: LearningLog)?

  private var log: LearningLog {
    if profileID == store.currentProfileID { return store.log }
    if let otherLog, otherLog.id == profileID { return otherLog.log }
    return LearningLog()
  }

  var body: some View {
    List {
      header
      Section {
        let today = log.today(now: Date(), calendar: .current)
        let week = log.thisWeek(now: Date(), calendar: .current)
        HStack(spacing: 12) {
          StatTile(value: today.characters, title: "今日の字", systemImage: "pencil")
          StatTile(value: week.characters, title: "今週の字", systemImage: "calendar")
          StatTile(value: week.days, title: "今週の日", systemImage: "flame.fill")
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
      }
      mapSection
      Section {
        let weak = log.weakCharacters
        if weak.isEmpty {
          Text("今はありません").foregroundStyle(.secondary)
        }
        ForEach(weak, id: \.characterID) { item in
          let canReplay = item.latestMiss.hasStrokes || item.latestMiss.strokes != nil
          Button {
            replaying = ReplayItem(weak: item)
          } label: {
            HStack(spacing: 16) {
              Text(Self.char(item.characterID)).font(.system(size: 36, weight: .bold))
              VStack(alignment: .leading) {
                Text("最近 \(item.misses) 回 書き直し")
                Text(item.reasons.map(RecordMapping.label).joined(separator: "・"))
                  .font(.subheadline).foregroundStyle(.secondary)
              }
              Spacer()
              if canReplay {
                Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(.tint)
              }
            }
            .contentShape(.rect)
          }
          .foregroundStyle(.primary)
          .disabled(!canReplay)
          .accessibilityHint(canReplay ? Text("書いた動きを見ます") : Text(""))
        }
      } header: {
        Text("苦手な字")
      } footer: {
        if !log.weakCharacters.isEmpty { Text("押すと、書いた動きを見られます。") }
      }
      Section {
        let album = log.album
        if album.isEmpty {
          Text("字を書くと、ここに並びます").foregroundStyle(.secondary)
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 16)], spacing: 16) {
          ForEach(album, id: \.characterID) { entry in AlbumCard(entry: entry) }
        }
      } header: {
        Text("成長アルバム")
      } footer: {
        Text("はじめて書いた字と、最近の字を並べています。")
      }
    }
    .navigationTitle("学習記録")
    .parentDetailWidth()
    // 見る子を変えたら、その子の記録を読む（使っている子は変えない）。
    .task(id: profileID) {
      if profileID != store.currentProfileID {
        otherLog = (profileID, store.log(for: profileID))
      }
    }
    .sheet(item: $replaying) { replay in
      ReplaySheet(item: replay.weak) { replaying = nil }
        .presentationSizing(.form)
        .pausesParentTimeout()
    }
  }

  /// どの子の記録か（見ている子）。
  private var header: some View {
    let name =
      store.profiles.profile(profileID).map { store.parentLabel(of: $0) }
      ?? String(localized: "お子さま")
    let isCurrent = profileID == store.currentProfileID
    return Section {
      VStack(alignment: .leading, spacing: 2) {
        Text(name).font(.title3.weight(.semibold))
        Text(isCurrent ? "いま使っている子の記録です" : "この子の記録です")
          .font(.subheadline).foregroundStyle(.secondary)
      }
      .accessibilityElement(children: .combine)
    }
  }

  // MARK: - 文字の地図

  private var mapSection: some View {
    let locked = lockedCount
    return Section {
      Picker("文字の種類", selection: $script) {
        ForEach(KanaScript.allCases, id: \.self) { Text($0.title).tag($0) }
      }
      .pickerStyle(.segmented)
      .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
      if locked > 0 {
        HStack {
          Label("お試しの字だけ書けます", systemImage: "lock.fill").foregroundStyle(.secondary)
          Spacer()
          Button("購入を見る", action: onShowPurchase).buttonStyle(.bordered)
        }
      }
      MapLegend()
      CharacterMapGrid(
        map: log.map, script: script,
        isLocked: { !purchases.entitlements.canWrite($0, in: script.entitlementScript) }
      )
      .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 12, trailing: 12))
    } header: {
      Text("文字の地図")
    }
  }

  /// この種類で、鍵のかかっている字の数。
  private var lockedCount: Int {
    let entitlement = script.entitlementScript
    guard !purchases.entitlements.isUnlocked(entitlement) else { return 0 }
    return 1
  }

  /// 字の ID（`hira.3042`）を字に戻す。
  static func char(_ id: String) -> String {
    guard let hex = id.split(separator: ".").last, let value = UInt32(hex, radix: 16),
      let scalar = Unicode.Scalar(value)
    else { return id }
    return String(Character(scalar))
  }
}

/// 数字の大きなタイル。
private struct StatTile: View {
  var value: Int
  var title: LocalizedStringKey
  var systemImage: String

  var body: some View {
    VStack(spacing: 4) {
      Image(systemName: systemImage).font(.subheadline).foregroundStyle(.tint)
      Text("\(value)").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
      Text(title).font(.footnote).foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 14)
    .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    .accessibilityElement(children: .combine)
  }
}

/// 書いた動きの再生のシート（`.form`。D217）。
private struct ReplaySheet: View {
  var item: WeakCharacter
  var onClose: () -> Void

  var body: some View {
    NavigationStack {
      VStack(spacing: 16) {
        // 線のデータは一覧に入れていないので、開いたときに読む。
        StrokeReplay(strokes: ProgressStore.shared.strokes(of: item.latestMiss) ?? [])
          .aspectRatio(1, contentMode: .fit)
          .frame(maxWidth: 360)
        Text(item.reasons.map(RecordMapping.label).joined(separator: "・"))
          .font(.subheadline).foregroundStyle(.secondary)
      }
      .padding(24)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(.systemGroupedBackground))
      .navigationTitle(String(localized: "「\(LearningRecordView.char(item.characterID))」を書いた動き"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) { Button(role: .close, action: onClose) }
      }
    }
    .tint(Theme.accent)
  }
}

/// 再生する苦手な字（シートに渡すため）。
private struct ReplayItem: Identifiable {
  var weak: WeakCharacter
  var id: String { weak.characterID }
}

/// 文字の地図（§3.8）。4つの状態で色分けする。鍵のかかった字は、色をつけず鍵の印を出す。
private struct CharacterMapGrid: View {
  var map: [String: MapState]
  var script: KanaScript
  var isLocked: (Character) -> Bool

  /// 地図の並び（行ごと。空きは nil）。かなは子どもの五十音表と同じ向き。ABC は左から右。
  private var rows: [[Character?]] {
    switch script {
    case .hiragana, .katakana:
      // 子どもの地図（五十音表）と同じ向き。あ行が右の列（D217）。
      return KanaTable.main(script).cells
    case .abc:
      return AbcTable.Page.allCases.flatMap { AbcTable.grid($0).cells }
    }
  }

  var body: some View {
    Grid(horizontalSpacing: 6, verticalSpacing: 6) {
      ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
        GridRow {
          ForEach(Array(row.enumerated()), id: \.offset) { _, char in
            if let char {
              cell(char)
            } else {
              Color.clear.aspectRatio(1, contentMode: .fit).frame(maxWidth: 64)
            }
          }
        }
      }
    }
    .padding(.vertical, 8)
  }

  private func cell(_ char: Character) -> some View {
    let locked = isLocked(char)
    let id = KanaTable.characterID(char, script: script) ?? ""
    let state = map[id] ?? .notYet
    return Text(String(char))
      .font(.title2.bold())
      .foregroundStyle(locked ? Color.secondary.opacity(0.5) : Color.primary)
      .frame(maxWidth: 64)
      .aspectRatio(1, contentMode: .fit)
      .background(
        locked ? Color.gray.opacity(0.08) : MapLegend.color(state), in: .rect(cornerRadius: 10)
      )
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(
        locked
          ? String(localized: "\(String(char))、ロックされています")
          : String(localized: "\(String(char))、\(MapLegend.name(state))"))
  }
}

private struct MapLegend: View {
  static func color(_ state: MapState) -> Color {
    switch state {
    case .notYet: Color.gray.opacity(0.12)
    case .practicing: Color.yellow.opacity(0.35)
    case .traced: Color.green.opacity(0.3)
    case .wroteAlone: Color.blue.opacity(0.35)
    }
  }

  static func name(_ state: MapState) -> String {
    switch state {
    case .notYet: String(localized: "まだ（たね）")
    case .practicing: String(localized: "練習中（め）")
    case .traced: String(localized: "なぞって書けた（つぼみ）")
    case .wroteAlone: String(localized: "何も見ないで書けた（はな）")
    }
  }

  var body: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), alignment: .leading)], spacing: 6) {
      ForEach([MapState.notYet, .practicing, .traced, .wroteAlone], id: \.self) { state in
        HStack(spacing: 6) {
          RoundedRectangle(cornerRadius: 4).fill(Self.color(state)).frame(width: 16, height: 16)
          Text(Self.name(state)).font(.footnote)
        }
      }
    }
  }
}

/// 成長アルバムの1文字（D83）。
private struct AlbumCard: View {
  var entry: AlbumEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(LearningRecordView.char(entry.characterID)).font(.title2.bold())
        Spacer()
        if let date = entry.firstSoloPass {
          Label(date.formatted(date: .numeric, time: .omitted), systemImage: "seal.fill")
            .foregroundStyle(.pink)
            .font(.caption.bold())
        }
      }
      HStack(spacing: 8) {
        page("最初", entry.first, traced: entry.firstWasTraced)
        Image(systemName: "arrow.right").foregroundStyle(.secondary)
        page("最近", entry.latest, traced: false)
      }
    }
    .padding(12)
    .background(.background.secondary, in: .rect(cornerRadius: 12))
  }

  private func page(_ title: LocalizedStringKey, _ record: CharacterRecord, traced: Bool)
    -> some View
  {
    VStack(spacing: 4) {
      LazyStrokeThumbnail(record: record)
        .frame(width: 80, height: 80)
      Text(title).font(.caption)
      if traced {
        Text("なぞって書いた").font(.caption2).foregroundStyle(.secondary)
      }
    }
  }
}

/// 線のデータを、表示するときに読んで出す絵（一覧には線を入れていない。D194）。
private struct LazyStrokeThumbnail: View {
  var record: CharacterRecord
  @State private var strokes: [[[Double]]] = []

  var body: some View {
    StrokeThumbnail(strokes: strokes)
      .task(id: record.id) { strokes = ProgressStore.shared.strokes(of: record) ?? [] }
  }
}

/// 記録した線の小さな絵。
private struct StrokeThumbnail: View {
  var strokes: [[[Double]]]

  var body: some View {
    Canvas { context, size in
      context.stroke(
        Path(CGRect(origin: .zero, size: size)), with: .color(.orange.opacity(0.4)), lineWidth: 1)
      let scale = size.width / 1000
      for stroke in strokes {
        context.stroke(
          StrokeReplay.path(stroke, scale: scale), with: .color(CanvasDrawing.inkColor),
          style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
      }
    }
    .background(Color(red: 0.98, green: 0.96, blue: 0.92))
  }
}

/// 子どもが書いた動きの再生（§3.8）。画を順に、点の数に合わせて少しずつ描く。
struct StrokeReplay: View {
  var strokes: [[[Double]]]
  @State private var start = Date()

  static func path(_ points: [[Double]], scale: Double, upTo count: Int? = nil) -> Path {
    var path = Path()
    let shown = points.prefix(count ?? points.count).filter { $0.count == 2 }
    guard let first = shown.first else { return path }
    path.move(to: CGPoint(x: first[0] * scale, y: first[1] * scale))
    for p in shown.dropFirst() { path.addLine(to: CGPoint(x: p[0] * scale, y: p[1] * scale)) }
    return path
  }

  var body: some View {
    TimelineView(.animation) { timeline in
      Canvas { context, size in
        CanvasDrawing.guide(in: &context, size: size)
        let scale = size.width / 1000
        // 1点を 1/60 秒、画のあいだを 0.4 秒として、繰り返し再生する。
        let total = strokes.reduce(0) { $0 + Double($1.count) / 60 + 0.4 } + 1
        var t = timeline.date.timeIntervalSince(start).truncatingRemainder(dividingBy: total)
        for stroke in strokes {
          let count = min(stroke.count, Int(t * 60))
          context.stroke(
            Self.path(stroke, scale: scale, upTo: count), with: .color(CanvasDrawing.inkColor),
            style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
          t -= Double(stroke.count) / 60 + 0.4
          if t < 0 { break }
        }
      }
    }
    .background(Color(red: 0.98, green: 0.96, blue: 0.92))
    .clipShape(RoundedRectangle(cornerRadius: 12))
    .accessibilityLabel("書いた動きの再生")
  }
}
