import ComposableArchitecture
import ContentModel
import EntitlementKit
import ParentGateKit
import PracticeKit
import RecordKit
import SoundKit
import SwiftUI

/// 仮のホームと、画面の行き来（D101）。ホームのボタン3つから入り、「←」でホームへ戻る。
struct ContentView: View {
  enum Screen: String, CaseIterable {
    case map = "もじ"
    case card = "字のカード"
    case letter = "かく"
    case word = "ことば"
    case shiritori = "しりとり"
    case shiritoriWord = "しりとりの ことば"
    case places = "まちの地図"
    case themes = "テーマ"
    case wordCards = "ことばのカード"
    case zukan = "ずかん"
    case letterWords = "もじから さがす"
    case town = "まち"
    case house = "いえ"
    case closet = "クローゼット"
  }

  /// nil はホーム。直接は書き換えず、`screen` を使う（動きと向きを付けるため）。
  @State private var screenState: Screen? = {
    #if DEBUG
      // 確かめ用: `-screen word|town|house|letter|closet|map|places|themes|wordCards` でその画面を直接開く。
      // `-mapChar そ` でその字のカードを開く。`-place ie`・`-theme fuku` でまちの地図の場所・テーマを選ぶ。
      if let name = UserDefaults.standard.string(forKey: "screen"),
        let screen = Screen.allCases.first(where: { "\($0)" == name })
      {
        return screen
      }
      if let char = UserDefaults.standard.string(forKey: "mapChar")?.first,
        KanaTable.script(of: char) != nil
      {
        return .card
      }
    #endif
    return nil
  }()

  /// 画面の入れ替えの向き（進む・戻る）。
  @State private var navigation = Motion.Navigation()

  /// いまの画面。変えると、進む・戻るの向きを決めて、動きを付けて入れ替える（D216）。
  private var screen: Screen? {
    get { screenState }
    nonmutating set {
      navigation.forward = Self.depth(newValue) >= Self.depth(screenState)
      withAnimation(Motion.screen) { screenState = newValue }
    }
  }

  /// 画面の深さ。深いほうへ行くのが「進む」。
  private static func depth(_ screen: Screen?) -> Int {
    switch screen {
    case nil: 0
    case .map, .places, .town: 1
    case .card, .themes, .zukan, .shiritori, .house: 2
    case .letter, .letterWords, .wordCards, .shiritoriWord, .closet: 3
    case .word: 4
    }
  }

  @State private var mapSelection: MapSelection = {
    var selection = MapSelection()
    #if DEBUG
      // 確かめ用: `-mapChar ニ` でその字の文字、`-mapScript katakana|abc`、`-mapPage extra`（ABC は `lower`・`digits`）、`-mapHalf 1`。
      let defaults = UserDefaults.standard
      if let char = defaults.string(forKey: "mapChar")?.first, KanaTable.script(of: char) != nil {
        selection = MapSelection(showing: char)
      }
      if let script = defaults.string(forKey: "mapScript").flatMap(KanaScript.init(rawValue:)) {
        selection.script = script
      }
      if defaults.string(forKey: "mapPage") == "extra" { selection.page = .extra }
      if let page = defaults.string(forKey: "mapPage").flatMap(AbcTable.Page.init(rawValue:)) {
        selection.abcPage = page
      }
      selection.half = defaults.integer(forKey: "mapHalf")
    #endif
    return selection
  }()
  /// 字のカードで選んでいる字（書く画面へ入る字）。
  @State private var cardChar: Character? = {
    #if DEBUG
      return UserDefaults.standard.string(forKey: "mapChar")?.first
    #else
      return nil
    #endif
  }()
  /// ことば画面を字のカードから開いたか（「←」の戻り先）。
  @State private var wordFromCard = false
  /// ことばの入口（まちの地図 → テーマ → ことばのカード）で選んだ場所とテーマ（D166）。
  @State private var selectedPlace: Place? = {
    #if DEBUG
      return UserDefaults.standard.string(forKey: "place").flatMap { WordMap.place(id: $0) }
    #else
      return nil
    #endif
  }()
  @State private var selectedTheme: WordTheme? = {
    #if DEBUG
      return UserDefaults.standard.string(forKey: "theme").flatMap { WordMap.theme(id: $0) }
    #else
      return nil
    #endif
  }()
  /// ことば画面をテーマのことばのカードから開いたか（「←」の戻り先）。
  @State private var wordFromCards = false
  /// テーマのことばのカードで、英語のことばを出しているか（「ABC」の旗。D67・D199）。
  @State private var themeEnglish: Bool = {
    #if DEBUG
      return UserDefaults.standard.bool(forKey: "themeEnglish")
    #else
      return false
    #endif
  }()
  /// ことば画面を、文字の地図のおためしのことばのカードから開いたか（「←」の戻り先。D92）。
  @State private var wordFromMap = false
  /// ことば画面をずかんから開いたか（「←」の戻り先。D181）。
  @State private var wordFromZukan = false
  /// ことば画面を「もじから さがす」から開いたか（「←」の戻り先。D181）。
  @State private var wordFromLetterWords = false
  @State private var wordStart: String? = {
    #if DEBUG
      // 確かめ用: `-screen word -startWord やま` でそのことばの書く画面を開く（`-simulateWord YES` と一緒に）。
      return UserDefaults.standard.string(forKey: "startWord")
    #else
      return nil
    #endif
  }()
  /// クローゼットを、いえから開いたか（「←」の戻り先。D185）。
  @State private var closetFromHouse = false
  /// しりとりの流れ（D35・D45・D70）。書く画面へ行って戻っても、同じ回を続けるため、ここで持つ。
  @State private var shiritoriStore = Store(initialState: ShiritoriFeature.State()) {
    ShiritoriFeature()
  }
  @State private var activity = WritingActivity()
  @State private var gateStore = Store(initialState: ParentGateFeature.State()) {
    ParentGateFeature()
  }
  /// 鍵の画面に出しているもの（nil なら出さない。D160）。元の画面の上に重ねる。
  @State private var lockedScript: Script?
  @State private var showsGate = false
  @State private var showsParentArea = false
  @Environment(\.scenePhase) private var scenePhase
  /// はじめての流れ（D23）。出していないときは nil。
  @State private var onboarding: OnboardingStage?
  @State private var showsProfilePicker = false
  /// おたのしみ ボックスを あける画面を出しているか（§3.3）。
  @State private var showsTreatBox = false
  /// まちを、ステッカーの入れ物を開いて始めるか（おたのしみ ボックスの「まちに はる」から）。
  @State private var townStartsWithStickers = false
  /// まちを、キャラクターのいえが見える所から始めるか（いえから「←」で戻ったとき。D213）。
  @State private var townFocusHouse = false
  /// 子どもの切り替えのために保護者用の確認を出しているか。
  @State private var gateForSwitch = false
  private let store = ProgressStore.shared
  private var gate: ParentGate { gateStore.gate }
  /// 子どもが書く画面（字・ことば・しりとりの ことば・はじめての流れの後半）にいるか（D197）。
  private var isWritingScreen: Bool {
    screen == .letter || screen == .word || screen == .shiritoriWord || onboarding == .child
  }

  /// 画面の入れ替えの印（これが変わると、新しい画面が動いて入る）。
  private struct ScreenKey: Hashable {
    var waiting: Bool
    var onboarding: String
    var screen: String
  }

  private var screenKey: ScreenKey {
    ScreenKey(
      waiting: store.isWaitingForFirstImport, onboarding: String(describing: onboarding),
      screen: String(describing: screen))
  }

  /// 「←」を出す画面（子どもの画面すべて。ホームと、はじめての流れ以外）。
  private var showsBack: Bool {
    onboarding == nil && !store.isWaitingForFirstImport && screen != nil
  }

  /// 画面の上に声の字幕を出す画面。書く画面は、字幕を自分で出す（書く場所の上）。
  private var showsCaption: Bool {
    guard onboarding == nil, let screen else { return false }
    switch screen {
    // 書く画面・しりとり・もじから さがす は、画面に出ている文を知っているので、自分で字幕を出す。
    case .letter, .word, .shiritoriWord, .shiritori, .letterWords: return false
    default: return true
    }
  }

  var body: some View {
    ZStack {
      screenContainer
        .id(screenKey)
        .transition(Motion.screenTransition(navigation))
    }
    // 「←」は、画面の入れ替えの上に重ねて、動かさない（D210・D216）。画面の一番上の段は、左をあける。
    .overlay(alignment: .topLeading) {
      if showsBack {
        BackButton(activity: activity) { goBack() }
          .padding(.leading, 32)
          .padding(.top, 12)
          .transition(Motion.overlayTransition)
      }
    }
    // 声の字幕（§3.9）。「←」・タブの段の下に出す。画面に同じ文があるときは出さない。
    .overlay {
      if showsCaption {
        CaptionBubble(top: captionTop)
      }
    }
    .childBackground()
    // iCloud の取り込みを待ち終わってから決める（D63）。選んだ子が変わったときも決め直す（D23）。
    .onChange(of: store.isWaitingForFirstImport, initial: true) { evaluateOnboarding() }
    .onChange(of: store.currentProfileID) { evaluateOnboarding() }
    // 書く画面にいるあいだは、消えた子の切り替えを待つ（D197）。
    .onChange(of: isWritingScreen, initial: true) { _, writing in store.setWritingActive(writing) }
    // iCloud のアカウントの見張りは、アプリを開いたときから始める（D197）。
    .task { store.startAccountWatch() }
    // 鍵の画面を重ねているあいだは、後ろの画面を VoiceOver などから隠す（D160）。
    .accessibilityHidden(lockedScript != nil)
    .task {
      // 2台目の最初の起動では、iCloud からの取り込みを最大10秒待つ（D63）。
      while store.isWaitingForFirstImport {
        try? await Task.sleep(for: .milliseconds(250))
        store.tickFirstImportWait()
      }
    }
    // 子どもの画面のダイアログは、標準のシートではなく独自のポップな見た目で出す（D155）。
    .onChange(of: showsGate) { _, shows in
      if shows {
        PopPresenter.shared.show(id: "gate", showsClose: false) {
          ParentGateSheet(
            store: gateStore,
            onPassed: {
              showsGate = false
              if gateForSwitch {
                gateForSwitch = false
                // 切り替えのための確認は、ここで使い切る。子どもが長押しで保護者用の画面へ入れないように（D193）。
                gateStore.send(.close)
                showsProfilePicker = true
              } else {
                showsParentArea = true
              }
            },
            onCancel: {
              showsGate = false
              gateForSwitch = false
              gateStore.send(.close)
            })
        }
      } else {
        PopPresenter.shared.dismiss(id: "gate")
      }
    }
    .onChange(of: showsProfilePicker) { _, shows in
      if shows {
        PopPresenter.shared.show(
          id: "profile", dismissesOnBackdrop: true, onDismiss: { showsProfilePicker = false }
        ) {
          ProfilePicker { id in
            store.switchProfile(to: id)
            showsProfilePicker = false
          }
        }
      } else {
        PopPresenter.shared.dismiss(id: "profile")
      }
    }
    .overlay {
      if let lockedScript {
        LockScreenView(script: lockedScript) { self.lockedScript = nil }
          .transition(Motion.overlayTransition)
      }
    }
    .animation(Motion.gentle, value: lockedScript)
    .overlay {
      if showsTreatBox {
        TreatBoxOpeningView(
          onTown: {
            showsTreatBox = false
            townStartsWithStickers = true
            townFocusHouse = false
            screen = .town
          },
          onClose: { showsTreatBox = false }
        )
        .transition(Motion.overlayTransition)
      }
    }
    .animation(Motion.gentle, value: showsTreatBox)
    .overlay { PopHost() }
    .fullScreenCover(isPresented: $showsParentArea) {
      ParentAreaView(
        onClose: {
          gateStore.send(.close)
          showsParentArea = false
        },
        onActivity: { gateStore.send(.touched) })
    }
    // 保護者用の画面は、5分操作がなければ閉じる（D49）。開いているあいだ1秒ごとと、アプリに戻ったときに確かめる。
    .onChange(of: showsParentArea) { _, shows in
      if shows { gateStore.send(.parentAreaOpened) }
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active, showsParentArea { checkParentExpiry() }
    }
    .task(id: showsParentArea) {
      guard showsParentArea else { return }
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1))
        checkParentExpiry()
      }
    }
    .onChange(of: gateStore.parentAreaExpired) { _, expired in
      if expired { showsParentArea = false }
    }
    #if DEBUG
      .onAppear {
        if UserDefaults.standard.bool(forKey: "showGate") { showsGate = true }
        // 確かめ用: `-orientation landscape|portrait` で向きを決める（スクリーンショット・UI テスト用）。
        if let name = UserDefaults.standard.string(forKey: "orientation"),
          let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        {
          let mask: UIInterfaceOrientationMask = name == "landscape" ? .landscapeRight : .portrait
          scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
        }
        // 確かめ用: `-seedSamples YES` で見本の記録を入れる。iCloud の同期が動いているときは入れない
        // （本物のデータに混ざって iCloud に上がるため）。`-localOnlyStore YES` などと一緒に使う。
        if UserDefaults.standard.bool(forKey: "seedSamples"), !store.isSyncRunning {
          DebugSeed.records()
        }
        // 確かめ用: `-seedRecords 3` できょうの字を3つ入れる。
        let seeded = UserDefaults.standard.integer(forKey: "seedRecords")
        if seeded > 0 { DebugSeed.today(count: seeded) }
        // 確かめ用: `-seedGrowth YES` で、あ行・か行を「はな」、さ行を「つぼみ」、た行を「め」にする。
        if UserDefaults.standard.bool(forKey: "seedGrowth") { DebugSeed.growth() }
        // 確かめ用: `-seedTown YES` で、5つの型を まち・クローゼットに置く（`debugSeedTown`。D168）。
        if UserDefaults.standard.bool(forKey: "seedTown"), !store.isSyncRunning {
          debugSeedTown(store)
        }
        // 確かめ用: `-seedZukan YES` で、ずかんの★と書けた字を入れる（`-inMemoryStore YES` などと一緒に）。
        if UserDefaults.standard.bool(forKey: "seedZukan"), !store.isSyncRunning {
          DebugSeed.zukan()
        }
        // 確かめ用: `-seedStickers 6` で、ステッカーを6枚持たせる。`-seedStickersPlaced YES` で、まちと ずかんに貼っておく。
        let stickerCount = UserDefaults.standard.integer(forKey: "seedStickers")
        if stickerCount > 0, !store.isSyncRunning {
          store.debugSeedStickers(
            count: stickerCount, placed: UserDefaults.standard.bool(forKey: "seedStickersPlaced"))
        }
        // 確かめ用: `-treatBox open`（あける前）・`-treatBox opened`（あいたところ）で、おたのしみ ボックスを出す。
        if UserDefaults.standard.string(forKey: "treatBox") != nil { showsTreatBox = true }
        if UserDefaults.standard.string(forKey: "openParent") != nil { showsParentArea = true }
      }
    #endif
  }

  /// いまの画面（ホーム・はじめての流れ・各画面）。
  @ViewBuilder
  private var screenContainer: some View {
    Group {
      if store.isWaitingForFirstImport {
        PreparingView()
      } else if let onboarding {
        switch onboarding {
        case .adult:
          OnboardingAdultView { evaluateOnboarding(after: .adult) }
        case .child:
          OnboardingChildView { evaluateOnboarding(after: .child) }
        }
      } else if let screen {
        if let tab = treasureTab(screen) {
          // たからもの（まち・いえ）は、「←」の右に大きなタブを出す（D212・D213・D216）。
          screenWithHeader(screen) {
            TreasureTabs(selection: tab) { switchTreasure(to: $0) }
          }
        } else if let title = TownTitle.text(for: screen) {
          screenWithHeader(screen) {
            Text(title)
              .font(.learning(36))
              .foregroundStyle(Theme.ink)
              .lineLimit(1)
              .minimumScaleFactor(0.6)
              .padding(.leading, 12)
              .accessibilityAddTraits(.isHeader)
              .accessibilityIdentifier("closetTitle")
          }
        } else {
          content(screen)
        }
      } else {
        home
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  /// 画面の上に、「←」のぶんをあけた段（タブ・題）を置く。「←」は ContentView が重ねる。
  private func screenWithHeader<Header: View>(
    _ screen: Screen, @ViewBuilder header: () -> Header
  ) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        Color.clear.frame(width: BackButton.size, height: BackButton.size)
        header().padding(.leading, 16)
        Spacer()
      }
      .padding(.horizontal, 32)
      .padding(.top, 12)
      content(screen)
    }
  }

  /// 声の字幕を出す高さ。タブ・題の段がある画面は、その下（タブにかぶせない）。
  private var captionTop: CGFloat {
    guard let screen else { return 12 }
    switch screen {
    case .map, .town, .house, .closet: return BackButton.size + 24
    default: return 12
    }
  }

  @ViewBuilder
  private func content(_ screen: Screen) -> some View {
    switch screen {
    case .map:
      MapView(
        selection: $mapSelection,
        onSelect: { char in
          cardChar = char
          self.screen = .card
        },
        onLocked: { lockedScript = $0 },
        onTrialWord: { text in
          wordStart = text
          wordFromCard = false
          wordFromCards = false
          wordFromZukan = false
          wordFromLetterWords = false
          wordFromMap = true
          self.screen = .word
        }
      )
      #if DEBUG
        .frame(
          maxWidth: UserDefaults.standard.double(forKey: "mapMaxWidth") > 0
            ? UserDefaults.standard.double(forKey: "mapMaxWidth") : .infinity)
      #endif
    case .card:
      if let cardChar {
        CharacterCardView(
          char: cardChar,
          onWrite: { self.screen = .letter },
          onWord: { text in
            wordStart = text
            wordFromCard = true
            wordFromCards = false
            wordFromZukan = false
            wordFromLetterWords = false
            wordFromMap = false
            self.screen = .word
          },
          onSearch: { self.screen = .letterWords },
          onLocked: { lockedScript = $0 })
      }
    case .letter:
      WritingCanvasView(activity: activity, start: cardChar, onLocked: { lockedScript = $0 })
    case .word:
      WordWritingView(
        activity: activity, start: wordStart,
        choices: wordFromMap
          ? wordStart.map { [$0] }
          : wordFromCards
            ? selectedTheme.map {
              themeEnglish ? WordArt.index.englishWords(in: $0) : WordArt.index.words(in: $0)
            } : nil
      ) { kind in
        wordFromMap = false
        wordFromCard = false
        wordFromCards = false
        wordFromZukan = false
        wordFromLetterWords = false
        closetFromHouse = false
        // 服はクローゼット、いえの物は いえの なか、ほかは まち（D53・D185）。
        switch kind {
        case .clothes: self.screen = .closet
        case .furniture: self.screen = .house
        default: openTown()
        }
      }
    case .shiritori:
      ShiritoriView(
        store: shiritoriStore, character: store.mainCharacter,
        pool: ShiritoriWords.pool(entitlements: PurchaseStore.shared.entitlements),
        onWrite: { word in
          wordStart = word
          self.screen = .shiritoriWord
        },
        onLocked: { lockedScript = $0 })
    case .shiritoriWord:
      // しりとりで選んだことばだけを書く。書き終えたら「つぎへ」で しりとりの画面へ戻る（D182）。
      WordWritingView(
        activity: activity, start: wordStart, locksWord: true, choices: wordStart.map { [$0] },
        finishButton: .init(title: "つぎへ", systemImage: "arrow.right.circle.fill")
      ) { _ in
        wordStart = nil
        shiritoriStore.send(.wordWritten)
        self.screen = .shiritori
      }
    case .zukan:
      ZukanView(
        onWrite: { text in
          wordStart = text
          wordFromCard = false
          wordFromCards = false
          wordFromLetterWords = false
          wordFromZukan = true
          wordFromMap = false
          self.screen = .word
        },
        onLocked: { lockedScript = $0 })
    case .letterWords:
      if let cardChar {
        LetterWordsView(
          char: cardChar,
          onWord: { text in
            wordStart = text
            wordFromCard = false
            wordFromCards = false
            wordFromZukan = false
            wordFromLetterWords = true
            wordFromMap = false
            self.screen = .word
          },
          onLocked: { lockedScript = $0 })
      }
    case .places:
      PlacesView(
        onSelect: { place in
          selectedPlace = place
          switch WordArt.index.entrance(of: place) {
          case .words(let theme):
            selectedTheme = theme
            themeEnglish = false
            self.screen = .wordCards
          case .themes:
            self.screen = .themes
          case nil:
            break
          }
        },
        onShiritori: { self.screen = .shiritori },
        onZukan: { self.screen = .zukan })
    case .themes:
      if let selectedPlace {
        ThemesView(place: selectedPlace) { theme in
          selectedTheme = theme
          themeEnglish = false
          self.screen = .wordCards
        }
      }
    case .wordCards:
      if let selectedTheme {
        WordCardsView(
          theme: selectedTheme, english: $themeEnglish,
          onSelect: { text in
            wordStart = text
            wordFromCard = false
            wordFromCards = true
            wordFromZukan = false
            wordFromLetterWords = false
            wordFromMap = false
            self.screen = .word
          },
          onLocked: { lockedScript = $0 })
      }
    case .town:
      TownView(
        startsWithStickers: townStartsWithStickers, focusHouse: townFocusHouse,
        onHouse: { switchTreasure(to: .house) })
    case .house:
      HouseView {
        closetFromHouse = true
        self.screen = .closet
      }
    case .closet: TownView(layer: .closet)
    }
  }

  private func treasureTab(_ screen: Screen) -> TreasureTabs.Tab? {
    switch screen {
    case .town: .town
    case .house: .house
    default: nil
    }
  }

  /// まち と いえ を、直接 行き来する。いえから まちへは、いえが見える所へ（D213）。
  private func switchTreasure(to tab: TreasureTabs.Tab) {
    withAnimation(Motion.screen) {
      switch tab {
      case .town:
        townStartsWithStickers = false
        townFocusHouse = true
        screen = .town
      case .house:
        townStartsWithStickers = false
        // いえに入ったので、まちの光る知らせは やめていく（D213）。
        if screen == .town { TownScene.countHouseEntered() }
        screen = .house
      }
    }
  }

  /// 「←」で一つ前へ（D101）。書く画面は字のカード、字のカードは文字の地図、地図はホーム。
  /// しりとりは、書く画面 → しりとり → まちの地図（D182）。
  /// ことばは、書く画面 → ことばのカード → テーマ（場所に2つ以上あるとき）→ まちの地図 → ホーム（D166）。
  private func goBack() {
    switch screen {
    case .letter: screen = cardChar == nil ? nil : .card
    case .card: screen = .map
    case .word where wordFromMap:
      wordFromMap = false
      wordStart = nil
      screen = .map
    case .word where wordFromCard:
      wordFromCard = false
      wordStart = nil
      screen = .card
    case .word where wordFromZukan:
      wordFromZukan = false
      wordStart = nil
      screen = .zukan
    case .word where wordFromLetterWords:
      wordFromLetterWords = false
      wordStart = nil
      screen = .letterWords
    case .letterWords: screen = .card
    case .zukan: screen = .places
    case .word where wordFromCards:
      wordFromCards = false
      wordStart = nil
      screen = .wordCards
    case .shiritoriWord:
      // 書き終えていないので、選び直せる。
      wordStart = nil
      shiritoriStore.send(.pickCancelled)
      screen = .shiritori
    case .shiritori:
      shiritoriStore.send(.left)
      screen = .places
    case .wordCards:
      if let selectedPlace, case .themes = WordArt.index.entrance(of: selectedPlace) {
        screen = .themes
      } else {
        screen = .places
      }
    case .themes: screen = .places
    // クローゼットは いえから開くので、「←」で いえへ戻る。まち・いえの「←」は ホームへ（D212）。
    case .closet where closetFromHouse:
      closetFromHouse = false
      screen = .house
    default: screen = nil
    }
    if screen == nil {
      townStartsWithStickers = false
      cardChar = nil
      selectedPlace = nil
      selectedTheme = nil
    }
  }

  /// ホーム: 大きなボタンは もじ と ことば の2つだけ（学ぶ所）。まちは ごほうびの置き場なので、上の列に置く（D212）。
  /// 顔・まち・歯車は上の列。高さが足りない端末（11インチの横向きなど）では、絵とボタンを少し小さくする。
  private var home: some View {
    GeometryReader { proxy in
      let compact = proxy.size.height < 900
      ScrollView(.vertical, showsIndicators: false) {
        homeContent(compact: compact, width: proxy.size.width)
          .frame(maxWidth: .infinity, minHeight: proxy.size.height)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  private func homeContent(compact: Bool, width: CGFloat) -> some View {
    VStack(spacing: 0) {
      HStack {
        // 使う子（D16）。押すと切り替えのシートを出す。
        Button {
          if store.confirmsProfileSwitch, !gate.isOpen(at: Date().timeIntervalSince1970) {
            gateForSwitch = true
            showsGate = true
          } else {
            showsProfilePicker = true
          }
        } label: {
          ProfileFace(face: store.currentProfile?.face ?? ProgressStore.faces[0], size: 64)
            .frame(width: 104, height: 104)
            .background(.white.opacity(0.85), in: .rect(cornerRadius: Theme.Radius.card))
            .softShadow()
        }
        .buttonStyle(.childPress)
        .accessibilityLabel("つかう こを かえる")
        Spacer()
        // たからもの（まち・いえ）: 集めた物が たまる ごほうびの場所（D212）。もじ・ことばと並べず、上の列に置く。
        TownEntryButton { openTown() }
        Spacer()
        // 保護者用の入口（D49）。2秒の長押しで開く（§5.3）。ゲートで守られているので、顔と同じ大きさ（D212）。
        Image(systemName: "gearshape.fill")
          .font(.system(size: 48))
          .foregroundStyle(Theme.inkSoft)
          .frame(width: 104, height: 104)
          .background(.white.opacity(0.85), in: .rect(cornerRadius: Theme.Radius.card))
          .softShadow()
          .contentShape(.rect)
          .onLongPressGesture(minimumDuration: 2) { openParentArea() }
          .accessibilityLabel("保護者用の画面")
          .accessibilityAddTraits(.isButton)
          .accessibilityAction { openParentArea() }
      }
      .padding(.horizontal, 32)
      .padding(.top, 12)
      Spacer(minLength: 8)
      // 主人公。押すと、手をふる（D212）。
      HomeCharacter(
        artSize: compact ? 200 : min(max(width * 0.42, 260), 380), showsCaption: !showsTreatBox)
      Spacer(minLength: 8)
      HStack(spacing: 32) {
        HomeButton(
          title: "もじ", systemImage: "character.book.closed.fill", color: Theme.accent,
          compact: compact
        ) {
          screen = .map
        }
        HomeButton(
          title: "ことば", systemImage: "text.bubble.fill", color: Theme.blue, compact: compact
        ) {
          wordStart = nil
          wordFromCard = false
          wordFromCards = false
          wordFromZukan = false
          wordFromLetterWords = false
          selectedPlace = nil
          selectedTheme = nil
          screen = .places
        }
      }
      .padding(.horizontal, 32)
      Spacer(minLength: 24)
    }
    // アプリを開いたまま日付が変わったら（夜中をまたぐ、時計が変わる、アプリに戻る）、おたのしみ ボックスを
    // 今日の分に読み直す（D194）。
    .modifier(DayRefresh(token: $dayToken))
    // 箱が待っていて、ホームにいるなら、真ん中に出す。あけずに閉じても、ホームに戻るたびに また出す（D212）。
    .onChange(of: boxWaitsOnHome, initial: true) { _, waits in
      if waits { showsTreatBox = true }
    }
  }

  private func openTown() {
    townStartsWithStickers = false
    townFocusHouse = false
    screen = .town
  }

  /// ホームにいて、あけられる箱が待っているか。
  private var boxWaitsOnHome: Bool {
    screen == nil && onboarding == nil && !store.isWaitingForFirstImport
      && treatBoxState == .ready
  }

  /// 日付が変わったときに増やして、ホームを読み直させる（D194）。
  @State private var dayToken = 0

  /// おたのしみ ボックスの、いまの状態（D214）。
  private var treatBoxState: TreatBoxState {
    _ = dayToken  // 日付が変わったら読み直す
    return store.treatBoxState()
  }

  /// はじめての流れを出すか決める。流れの途中では決め直さず、終わったときだけ次を決める。
  private func evaluateOnboarding(after finished: OnboardingStage? = nil) {
    guard finished != nil || onboarding == nil else { return }
    let next = store.onboardingStage
    // 前半を終えたら、すぐ後半へ。後半を終えたら（または「←」で抜けたら）ホームへ。
    onboarding = finished == .child ? nil : next
    if finished == .child { screen = nil }
  }

  /// 保護者用の画面の上に、シートやブラウザや購入の画面が出ているあいだは切らない。閉じたら、また5分から（D193）。
  private func checkParentExpiry() {
    if ParentModalTracker.shared.isPresenting {
      gateStore.send(.touched)
    } else {
      gateStore.send(.checkExpiry)
    }
  }

  private func openParentArea() {
    if gate.isOpen(at: Date().timeIntervalSince1970) {
      showsParentArea = true
    } else {
      showsGate = true
    }
  }
}

/// 最初の取り込みを待つあいだの画面（D63）。エラーや数字は出さず、やさしく待つ。
private struct PreparingView: View {
  var body: some View {
    VStack(spacing: 32) {
      MainCharacterArt(character: ProgressStore.shared.mainCharacter, size: 220)
      Text("もうすぐ あそべるよ")
        .font(.ui(36, bold: true))
        .foregroundStyle(Theme.ink)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .combine)
  }
}

/// ホームの大きなボタン（約104pt 以上。D101）。丸い大きな形とやわらかい影（D152）。2つだけなので、大きく出す（D212）。
private struct HomeButton: View {
  var title: LocalizedStringKey
  var systemImage: String
  var color: Color
  /// 高さが足りないとき（11インチの横向きなど）は低くする。
  var compact = false
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: compact ? 8 : 20) {
        Image(systemName: systemImage).font(.system(size: compact ? 64 : 96, weight: .bold))
        Text(title).font(.ui(compact ? 40 : 52, bold: true))
      }
      .foregroundStyle(.white)
      .frame(maxWidth: .infinity, minHeight: compact ? 170 : 280)
      .background(color.gradient, in: .rect(cornerRadius: Theme.Radius.button))
      .softShadow()
    }
    .buttonStyle(.childPress)
  }
}

/// ホームの上の列の「たからもの」（D212）。集めた物が たまる ごほうびの場所（まち・いえ）の入口。丸い形で、たからばこの絵を見せる。
private struct TownEntryButton: View {
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: 0) {
        Image("part-takaramono")
          .resizable()
          .scaledToFit()
          .frame(width: 84, height: 66)
        Text("たからもの").font(.ui(18, bold: true)).foregroundStyle(Theme.ink)
          .lineLimit(1).minimumScaleFactor(0.75)
      }
      .frame(width: 136, height: 136)
      .background(Circle().fill(.white.opacity(0.92)))
      .overlay(Circle().stroke(Theme.green, lineWidth: 5))
      .softShadow()
      .contentShape(.circle)
    }
    .buttonStyle(.childPress)
    .accessibilityLabel("たからもの")
    .accessibilityIdentifier("townButton")
  }
}

/// ホームのキャラクター。押すと、手をふる（D212）。夜は、ときどき目をとじる（§3.5）。
/// 声の字幕は、このキャラクターの吹き出しに出す（D216）。
private struct HomeCharacter: View {
  /// キャラクターの絵の大きさ。
  var artSize: CGFloat = 220
  /// 声の字幕を、吹き出しに出すか（おたのしみ ボックスが出ているあいだは出さない）。
  var showsCaption = true
  /// はじめての流れで選んだキャラクター（D39）。
  private var character: MainCharacter { ProgressStore.shared.mainCharacter }
  @State private var waving = false
  @State private var hop = false
  @State private var waveTask: Task<Void, Never>?

  private var line: String {
    if showsCaption, let caption = VoicePlayer.shared.caption { return caption }
    return waving ? String(localized: "やあ！") : String(localized: "たのしく\nかこうね！")
  }

  var body: some View {
    VStack(spacing: 4) {
      SpeechBubble(tail: .down, tailOffset: -24, tilt: -2, popKey: line) {
        Text(line)
          .font(.ui(32, bold: true))
          // 2行とも出す（高さが足りないときに「…」で切れないように）。
          .fixedSize(horizontal: false, vertical: true)
      }
      .animation(nil, value: line)
      Button {
        waving = true
        withAnimation(Motion.pop) { hop = true }
        waveTask?.cancel()
        waveTask = Task {
          try? await Task.sleep(for: .seconds(1.2))
          guard !Task.isCancelled else { return }
          waving = false
          withAnimation(Motion.gentle) { hop = false }
        }
      } label: {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
          let sleepy =
            TownClock.phase(now: timeline.date).isSleepy
            && Int(timeline.date.timeIntervalSinceReferenceDate) % 9 >= 6
          MainCharacterArt(
            character: character, size: artSize,
            pose: waving ? .wave : sleepy ? .sleep : .normal)
        }
        .frame(width: artSize, height: artSize)
        .offset(y: hop ? -16 : 0)
      }
      .buttonStyle(.childPress)
      .padding(.top, 12)
      .accessibilityLabel("しゅじんこう")
      .accessibilityIdentifier("homeCharacter")
    }
    .frame(maxWidth: 480)
  }
}

#Preview {
  ContentView()
}
