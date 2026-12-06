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
  @State private var lock: LockRequest?
  /// 保護者用のシート（D217）。確認から保護者用の画面まで、1枚の標準のシートの中で入れ替える。
  @State private var showsParentSheet = false
  /// そのシートの中で、確認を通って保護者用の画面を出しているか。
  @State private var showsParentArea = false
  /// 鍵のカードの「おとなのひとへ」から来たとき、開こうとしたもの（D228）。保護者用の画面が購入から始まる。
  @State private var purchaseIntent: LockTarget?
  @Environment(\.scenePhase) private var scenePhase
  /// はじめての流れ（D23）。出していないときは nil。
  @State private var onboarding: OnboardingStage?
  @State private var showsProfilePicker = false
  /// おたのしみ ボックスを あける画面を出しているか（§3.3）。
  @State private var showsTreatBox = false
  /// ホームの「たからもの」ボタンの場所（箱が飛び出す・戻る先。D219）。
  @State private var treasureFrame: CGRect = .zero
  /// まちを、ステッカーの入れ物を開いて始めるか（おたのしみ ボックスの「まちに はる」から）。
  @State private var townStartsWithStickers = false
  /// 子どもの切り替えのために保護者用の確認（`.form` のシート）を出しているか。
  @State private var showsSwitchGate = false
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
      // まち と いえ は、1つの画面（たからもの）の中で横にすべるので、同じ印にする（D219）。
      // 両方とも Optional のまま文字にする（片方だけ Optional を外すと、印が食い違い、最初の切り替えで たからもの全体が作り直される。D230）。
      screen: String(describing: screen == .house ? Screen.town : screen))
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
    // クローゼットは、主人公の吹き出しで言う。ずかんは、開いたカードに同じ文が出ている（D222）。
    case .letter, .word, .shiritoriWord, .shiritori, .letterWords, .closet, .zukan: return false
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
        CaptionBubble(
          onScreen: lock.map(LockScreenView.onScreenLines(for:)) ?? [], top: captionTop)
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
    .accessibilityHidden(lock != nil)
    .task {
      // 2台目の最初の起動では、iCloud からの取り込みを最大10秒待つ（D63）。
      while store.isWaitingForFirstImport {
        try? await Task.sleep(for: .milliseconds(250))
        store.tickFirstImportWait()
      }
    }
    // 子どもの画面のダイアログは、標準のシートではなく独自のポップな見た目で出す（D155）。
    // 保護者の確認と保護者用の画面は、標準のシートで出す（D217）。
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
    // 鍵のカードは、共通の重ねる表示（PopHost）のまん中のカードで出す（D220）。
    .onChange(of: lock) { _, request in
      if let request {
        PopPresenter.shared.show(
          id: "lock", dismissesOnBackdrop: true, closeIdentifier: "lockClose", sound: nil,
          onDismiss: { lock = nil }
        ) {
          LockScreenView(request: request) { askAdult(for: $0) }
        }
      } else {
        PopPresenter.shared.dismiss(id: "lock")
      }
    }
    .overlay {
      if showsTreatBox {
        TreatBoxOpeningView(
          origin: treasureFrame,
          onTown: {
            showsTreatBox = false
            townStartsWithStickers = true
            screen = .town
          },
          onClose: { showsTreatBox = false }
        )
        .transition(.opacity)
      }
    }
    .animation(Motion.gentle, value: showsTreatBox)
    .overlay { PopHost() }
    .sheet(
      isPresented: $showsParentSheet,
      onDismiss: {
        gateStore.send(.close)
        showsParentArea = false
        purchaseIntent = nil
      }
    ) {
      ParentSheetView(
        gateStore: gateStore, showsParentArea: $showsParentArea, purchaseIntent: purchaseIntent,
        onClose: { showsParentSheet = false })
    }
    .sheet(
      isPresented: $showsSwitchGate,
      onDismiss: {
        // 切り替えのための確認は、ここで使い切る。子どもが長押しで保護者用の画面へ入れないように（D193）。
        gateStore.send(.close)
      }
    ) {
      ParentGateSheet(
        store: gateStore,
        onPassed: {
          showsSwitchGate = false
          showsProfilePicker = true
        },
        onCancel: { showsSwitchGate = false }
      )
      .presentationSizing(.form)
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
      if expired { showsParentSheet = false }
    }
    #if DEBUG
      .onAppear {
        if UserDefaults.standard.bool(forKey: "showGate") { showsParentSheet = true }
        // 確かめ用: `-orientation landscape|portrait` で向きを決める（スクリーンショット・UI テスト用）。
        if let name = UserDefaults.standard.string(forKey: "orientation"),
          let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        {
          let mask: UIInterfaceOrientationMask = name == "landscape" ? .landscapeRight : .portrait
          scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
        }
        // 確かめ用: `-seedChildren YES` で、子を2人にする（保護者用の画面の、子を選ぶメニュー用）。
        if UserDefaults.standard.bool(forKey: "seedChildren"), !store.isSyncRunning {
          DebugSeed.children()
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
        if UserDefaults.standard.string(forKey: "openParent") != nil {
          showsParentSheet = true
          showsParentArea = true
        }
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
          // たからもの（まち・いえ）は、絵が画面いっぱい。上の真ん中に、大きなタブが浮かぶ（D212・D213・D219）。
          TreasureView(
            tab: tab, startsWithStickers: townStartsWithStickers,
            onSelect: { switchTreasure(to: $0) },
            onCloset: {
              closetFromHouse = true
              self.screen = .closet
            })
        } else {
          content(screen)
        }
      } else {
        home
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        onLocked: { lock = .letter($0) },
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
          onLocked: { lock = .word($0) })
      }
    case .letter:
      WritingCanvasView(
        activity: activity, start: cardChar, onLocked: { lock = .letter($0) })
    case .word:
      WordWritingView(
        activity: activity, start: wordStart,
        choices: wordFromMap
          ? wordStart.map { [$0] }
          : wordFromCards
            ? selectedTheme.map {
              let availability = WordAccess.availability(
                entitlements: PurchaseStore.shared.entitlements)
              return themeEnglish
                ? WordArt.index.englishWords(in: $0, availability: availability)
                : WordArt.index.words(in: $0, availability: availability)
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
        onLocked: { lock = .word($0) })
    case .shiritoriWord:
      // しりとりで選んだことばだけを書く。書き終えたら「つぎへ」で しりとりの画面へ戻る（D182）。
      WordWritingView(
        activity: activity, start: wordStart, locksWord: true, choices: wordStart.map { [$0] },
        finishButton: .init(title: "つぎへ", systemImage: "arrow.right.circle.fill")
      ) { _ in
        wordStart = nil
        shiritoriStore.send(.wordWritten)
        // 書いているあいだに鍵がかかったとき（返金など）は、しりとりを出る。
        if PurchaseStore.shared.entitlements.hiraganaWordsOpen {
          self.screen = .shiritori
        } else {
          openTown()
        }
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
        onLocked: { lock = .word($0) })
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
          onLocked: { lock = .word($0) })
      }
    case .places:
      PlacesView(
        onSelect: { place in
          selectedPlace = place
          switch WordArt.index.entrance(
            of: place,
            availability: WordAccess.availability(entitlements: PurchaseStore.shared.entitlements)
          ) {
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
        onShiritori: {
          // ことばが ねむっているあいだ（何も買っていない）は、しりとりも ねむっている（D223）。
          if PurchaseStore.shared.entitlements.hiraganaWordsOpen {
            self.screen = .shiritori
          } else {
            lock = .word(.hiraganaWords)
          }
        },
        shiritoriLocked: !PurchaseStore.shared.entitlements.hiraganaWordsOpen,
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
          onLocked: { lock = .word($0) })
      }
    case .town, .house: EmptyView()  // たからもの（`TreasureView`）が出す
    case .closet: ClosetView()
    }
  }

  private func treasureTab(_ screen: Screen) -> TreasureTabs.Tab? {
    switch screen {
    case .town: .town
    case .house: .house
    default: nil
    }
  }

  /// まち と いえ を、上のタブで行き来する（D213・D222）。
  private func switchTreasure(to tab: TreasureTabs.Tab) {
    withAnimation(Motion.screen) {
      switch tab {
      case .town:
        townStartsWithStickers = false
        screen = .town
      case .house:
        townStartsWithStickers = false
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
      if let selectedPlace,
        case .themes = WordArt.index.entrance(
          of: selectedPlace,
          availability: WordAccess.availability(entitlements: PurchaseStore.shared.entitlements))
      {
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

  /// ホーム（D219。`HomeView`）。
  private var home: some View {
    HomeView(
      showsTreatBox: showsTreatBox,
      onMoji: { screen = .map },
      onKotoba: { goToWords() },
      onTown: { openTown() },
      onSwitchProfile: {
        if store.confirmsProfileSwitch, !gate.isOpen(at: Date().timeIntervalSince1970) {
          showsSwitchGate = true
        } else {
          showsProfilePicker = true
        }
      },
      onParent: { openParentArea() },
      treasureFrame: $treasureFrame
    )
    // アプリを開いたまま日付が変わったら（夜中をまたぐ、時計が変わる、アプリに戻る）、おたのしみ ボックスを
    // 今日の分に読み直す（D194）。
    .modifier(DayRefresh(token: $dayToken))
    // 箱が待っていて、ホームにいるなら、真ん中に出す。あけずに閉じても、ホームに戻るたびに また出す（D212）。
    .onChange(of: boxWaitsOnHome, initial: true) { _, waits in
      if waits { showsTreatBox = true }
    }
  }

  /// 「ことば」（まちの地図）へ。ホームの「ことば」と、何もない まちの案内から。
  private func goToWords() {
    wordStart = nil
    wordFromCard = false
    wordFromCards = false
    wordFromZukan = false
    wordFromLetterWords = false
    selectedPlace = nil
    selectedTheme = nil
    screen = .places
  }

  private func openTown() {
    townStartsWithStickers = false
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

  /// 鍵のカードの「おとなのひとへ」（D228）。カードを閉じて、保護者用の確認（九九）を出す。
  /// 前の確認がまだ有効でも、必ずもう一度聞く。通ったら購入の項目から始まる。
  /// 戻る・まちがいのときは、何も出さずに子どもの画面へ戻る。
  private func askAdult(for target: LockTarget) {
    lock = nil
    purchaseIntent = target
    gateStore.send(.close)
    showsParentArea = false
    showsParentSheet = true
  }

  private func openParentArea() {
    // 確認が有効なら、シートを出した最初から保護者用の画面。そうでなければ確認から（D217）。
    showsParentArea = gate.isOpen(at: Date().timeIntervalSince1970)
    showsParentSheet = true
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

#Preview {
  ContentView()
}
