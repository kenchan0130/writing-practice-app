import ContentModel
import PracticeKit
import SpriteKit
import UIKit

/// キャラクターのいえ（いえの なか）の場面（§3.4・D74・D82・D185）。
/// あたたかい部屋に、棚（4つ）・床（2つ）・壁（2つ）の決まった置き場所があり、書いた いえの物が そこに出る。
/// 主人公は部屋の中にいて、ときどき物のところへ行って使う。物を つつくと はずんで、名前を言う。
/// 置き場所の計算は `HouseLayout`、どれを出すかは `ToyBoxBoard`（入りきらない物は おもちゃばこ）。
final class HouseScene: SKScene {
  /// 出している物ひとつ。
  struct Thing: Equatable {
    let object: PlacedObject
    let spot: HouseSpot
    let slot: Int
  }

  private var things: [Thing] = []
  private var mainCharacter: MainCharacter = .ton
  private var thingNodes: [UUID: SKSpriteNode] = [:]
  private var heroNode: SKSpriteNode?
  // ステッカー（D213。`HouseScene+Stickers.swift`）。
  var houseStickers: [TownSticker] = []
  var stickerMode = false
  var onStickerPeel: ((UUID) -> Void)?
  // おもちゃばこの入れ物（D233）。開いているあいだ、物は止まって ゆれ、押すと しまえる。
  var toyMode = false
  var onToyPutAway: ((UUID) -> Void)?
  /// 開いているあいだに「また あそぼうね」を言ったか（開くたびに1回）。
  private var toyPutSpoken = false

  // 家具（おもちゃばこ・たんす。`HouseView` のボタン）の大きさと横の位置。床の物を よけるのにも使う。
  static func furnitureSide(_ size: CGSize) -> CGFloat {
    min(size.height * 0.3, size.width * 0.2)
  }
  static func toyBoxSide(_ size: CGSize) -> CGFloat { max(furnitureSide(size) * 0.95, 104) }
  static func closetSide(_ size: CGSize) -> CGFloat { max(furnitureSide(size) * 1.2, 104) }
  static func toyBoxCenterX(_ size: CGSize) -> CGFloat { furnitureSide(size) * 0.5 + 8 }
  static func closetCenterX(_ size: CGSize) -> CGFloat {
    size.width - furnitureSide(size) * 0.6 - 8
  }

  /// 上に浮かぶ「←」とタブの帯の高さ。かべの物は、この下に置く。
  static let topControlBand: CGFloat = 170
  private static let outline = UIColor(red: 0.29, green: 0.204, blue: 0.157, alpha: 1)  // #4a3428
  var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }
  /// 物の大きさの元（縦長でも横長でも、部屋に収まる）。
  var unit: CGFloat { min(size.height, size.width * 1.15) }
  private var objectSize: CGFloat { unit * 0.2 }

  /// 大きさ 0 で作り、画面の大きさを受け取ってから はじめて部屋を作る
  /// （仮の大きさで作ってから作り直すと、物の大きさが 目の前で変わって見える。D222）。
  override init(size: CGSize = .zero) {
    super.init(size: size)
    scaleMode = .resizeFill
    backgroundColor = UIColor(red: 1, green: 0.93, blue: 0.84, alpha: 1)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func didChangeSize(_ oldSize: CGSize) { rebuild() }

  /// 出す物を知らせる。変わったら、部屋を作り直す。
  func show(_ board: ToyBoxBoard) {
    let spots: [(ShelfGroup, HouseSpot)] = [
      (.houseShelf, .shelf), (.houseFloor, .floor), (.houseWall, .wall),
    ]
    let next = spots.flatMap { group, spot in
      board.shown(group).map { Thing(object: $0.object, spot: spot, slot: $0.slot) }
    }
    guard next != things || heroNode == nil else { return }
    // 入れ物を開いているあいだは、出し入れした物のノードだけ足し引きする（作り直すのは、閉じたとき1回）。
    if toyMode, heroNode != nil, applyToyChange(next) { return }
    things = next
    rebuild()
  }

  func setCharacter(_ character: MainCharacter) {
    guard character != mainCharacter else { return }
    mainCharacter = character
    rebuild()
  }

  // MARK: 部屋

  private func rebuild() {
    guard size.width > 0, size.height > 0 else { return }
    removeAllChildren()
    removeAllActions()
    thingNodes = [:]
    heroNode = nil
    addRoom()
    var placed: [(thing: Thing, node: SKSpriteNode, slot: HouseSlot)] = []
    for thing in things {
      let slots = HouseLayout.slots(thing.spot)
      guard slots.indices.contains(thing.slot) else { continue }
      let slot = slots[thing.slot]
      let node = makeThing(thing, slot: slot)
      addChild(node)
      thingNodes[thing.object.id] = node
      placed.append((thing, node, slot))
    }
    addHero(placed)
    addStickers()
  }

  private func shape(_ node: SKShapeNode, fill: UIColor, line: CGFloat = 3, z: CGFloat)
    -> SKShapeNode
  {
    node.fillColor = fill
    node.strokeColor = line > 0 ? Self.outline : .clear
    node.lineWidth = line
    node.zPosition = z
    return node
  }

  /// かべ・まど・ゆか・ラグ・たな。奥から順に描く。
  /// 部屋（かべ・まど・ゆか・ラグ・たな）。動かないので、まとめて1枚の絵にして描く（図形がたくさんあると、カクつく）。
  private func addRoom() {
    let room = SKEffectNode()
    room.shouldRasterize = true
    room.zPosition = -20
    addChild(room)
    let w = size.width
    let h = size.height
    let floorTop = h * CGFloat(HouseLayout.floorTop)
    // かべ: 上が こい、あたたかい色。
    let wall = SKSpriteNode(texture: SKTexture(image: Self.wallGradient()))
    wall.size = size
    wall.position = CGPoint(x: w / 2, y: h / 2)
    wall.zPosition = -20
    room.addChild(wall)
    // かべの もよう（うすい 水玉）。
    let dotColor = UIColor(red: 1, green: 0.84, blue: 0.72, alpha: 0.7)
    let step = max(unit * 0.16, 60)
    var row = 0
    var y = floorTop + step * 0.6
    while y < h {
      var x = step * (row % 2 == 0 ? 0.5 : 1.0)
      while x < w {
        let dot = SKShapeNode(circleOfRadius: unit * 0.012)
        dot.position = CGPoint(x: x, y: y)
        room.addChild(shape(dot, fill: dotColor, line: 0, z: -19))
        x += step
      }
      y += step * 0.8
      row += 1
    }
    // まど: 空と雲。
    let windowFrame = self.windowFrame
    let windowSize = windowFrame.size
    let window = SKShapeNode(
      rectOf: windowSize, cornerRadius: unit * 0.02)
    window.position = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
    room.addChild(
      shape(window, fill: UIColor(red: 0.75, green: 0.9, blue: 1, alpha: 1), line: 5, z: -18))
    let cloud = SKShapeNode(
      ellipseOf: CGSize(width: windowSize.width * 0.45, height: windowSize.height * 0.3))
    cloud.position = CGPoint(x: windowSize.width * 0.1, y: windowSize.height * 0.12)
    window.addChild(shape(cloud, fill: .white, line: 0, z: 0.1))
    let cloud2 = SKShapeNode(
      ellipseOf: CGSize(width: windowSize.width * 0.3, height: windowSize.height * 0.22))
    cloud2.position = CGPoint(x: -windowSize.width * 0.2, y: -windowSize.height * 0.15)
    window.addChild(shape(cloud2, fill: .white, line: 0, z: 0.1))
    let bar = SKShapeNode(rectOf: CGSize(width: 5, height: windowSize.height))
    window.addChild(shape(bar, fill: Self.outline, line: 0, z: 0.2))
    let sill = SKShapeNode(
      rectOf: CGSize(width: windowSize.width * 1.12, height: unit * 0.018),
      cornerRadius: unit * 0.008)
    sill.position = CGPoint(x: 0, y: -windowSize.height / 2 - unit * 0.006)
    window.addChild(
      shape(sill, fill: UIColor(red: 0.95, green: 0.71, blue: 0.42, alpha: 1), z: 0.3))
    // ゆか: 木の板。
    let floor = SKShapeNode(rect: CGRect(x: -4, y: -4, width: w + 8, height: floorTop + 4))
    room.addChild(
      shape(floor, fill: UIColor(red: 0.96, green: 0.8, blue: 0.58, alpha: 1), line: 0, z: -15))
    let plank = UIColor(red: 0.9, green: 0.7, blue: 0.47, alpha: 1)
    for index in 1..<4 {
      let line = SKShapeNode(
        rect: CGRect(x: 0, y: floorTop * CGFloat(index) / 4, width: w, height: 3))
      room.addChild(shape(line, fill: plank, line: 0, z: -14))
    }
    let trim = SKShapeNode(rect: CGRect(x: -4, y: floorTop, width: w + 8, height: unit * 0.022))
    room.addChild(shape(trim, fill: UIColor(red: 0.95, green: 0.71, blue: 0.42, alpha: 1), z: -13))
    // ラグ: 主人公が ふだん立つところ。
    let rug = SKShapeNode(ellipseOf: CGSize(width: w * 0.42, height: h * 0.13))
    rug.position = CGPoint(x: w * CGFloat(HouseLayout.homeX), y: h * CGFloat(HouseLayout.homeY))
    room.addChild(shape(rug, fill: UIColor(red: 1, green: 0.78, blue: 0.82, alpha: 1), z: -12))
    let rugIn = SKShapeNode(ellipseOf: CGSize(width: w * 0.32, height: h * 0.09))
    rugIn.position = rug.position
    room.addChild(
      shape(rugIn, fill: UIColor(red: 1, green: 0.9, blue: 0.92, alpha: 1), line: 0, z: -11.5))
    // たな: 板と、板を ささえる 金具。
    let (x0, x1, shelfY) = shelfFrame
    let thick = unit * 0.024
    for x in [x0 + (x1 - x0) * 0.12, x1 - (x1 - x0) * 0.12] {
      let path = CGMutablePath()
      path.move(to: CGPoint(x: x - thick * 0.6, y: shelfY - thick))
      path.addLine(to: CGPoint(x: x + thick * 0.6, y: shelfY - thick))
      path.addLine(to: CGPoint(x: x - thick * 0.6, y: shelfY - thick * 3.2))
      path.closeSubpath()
      room.addChild(
        shape(
          SKShapeNode(path: path), fill: UIColor(red: 0.79, green: 0.5, blue: 0.24, alpha: 1),
          z: -10))
    }
    let board = SKShapeNode(
      rect: CGRect(x: x0, y: shelfY - thick, width: x1 - x0, height: thick),
      cornerRadius: thick * 0.3)
    room.addChild(shape(board, fill: UIColor(red: 0.95, green: 0.71, blue: 0.42, alpha: 1), z: -9))
  }

  private static func wallGradient() -> UIImage {
    UIGraphicsImageRenderer(size: CGSize(width: 8, height: 256)).image { context in
      let colors = [
        UIColor(red: 1, green: 0.89, blue: 0.8, alpha: 1).cgColor,
        UIColor(red: 1, green: 0.96, blue: 0.88, alpha: 1).cgColor,
      ]
      guard
        let gradient = CGGradient(
          colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])
      else { return }
      context.cgContext.drawLinearGradient(
        gradient, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
    }
  }

  /// まど。上の操作の帯（「←」とタブ。約150pt）の下に おさめる。
  private var windowFrame: CGRect {
    let size = CGSize(width: min(self.size.width * 0.24, unit * 0.3), height: unit * 0.17)
    let midY = min(
      self.size.height * 0.86, self.size.height - Self.topControlBand - size.height / 2)
    return CGRect(
      x: self.size.width * 0.3 - size.width / 2, y: midY - size.height / 2, width: size.width,
      height: size.height)
  }

  /// たなの左右のはしと、板の上の面の高さ。横向きは、高さが足りないので、
  /// 棚の物が まどに かからない高さまで下げ、おもちゃばこの上に かからないよう右へ寄せる（D221）。
  private var shelfFrame: (x0: CGFloat, x1: CGFloat, y: CGFloat) {
    let w = size.width
    let h = size.height
    let x0 = w * CGFloat(HouseLayout.shelfMinX)
    let x1 = w * CGFloat(HouseLayout.shelfMaxX)
    let y = h * CGFloat(HouseLayout.shelfY)
    guard w > h else { return (x0, x1, y) }
    let shelfThing = objectSize * CGFloat(HouseLayout.slots(.shelf).first?.scale ?? 0.62)
    return (
      max(x0, Self.toyBoxCenterX(size) + Self.toyBoxSide(size) / 2 + 16), x1,
      min(y, windowFrame.minY - shelfThing - 12)
    )
  }

  // MARK: 物

  /// 物を置き場所に置く。棚・床の物は、絵の中身の下のはしを 置き場所の高さに合わせる。壁の物は 真ん中。
  private func makeThing(_ thing: Thing, slot: HouseSlot) -> SKSpriteNode {
    let word = thing.object.baseWord
    let node = SKSpriteNode(texture: WordArt.texture(word: word))
    node.name = thing.object.id.uuidString
    let side = objectSize * CGFloat(slot.scale)
    node.size = CGSize(width: side, height: side)
    let content = WordArt.contentFrame(word: word)
    switch thing.spot {
    case .shelf, .floor:
      node.anchorPoint = CGPoint(x: content.midX, y: 1 - content.maxY)
    case .wall:
      node.anchorPoint = CGPoint(x: content.midX, y: 1 - content.midY)
    }
    var x = size.width * CGFloat(slot.x)
    var y = size.height * CGFloat(slot.y)
    if thing.spot == .shelf {
      // 棚の物は、棚の板の上に、板の はしからの割合で並べる。
      let shelf = shelfFrame
      let ratio = (slot.x - HouseLayout.shelfMinX) / (HouseLayout.shelfMaxX - HouseLayout.shelfMinX)
      x = shelf.x0 + (shelf.x1 - shelf.x0) * CGFloat(ratio)
      y = shelf.y
    }
    if thing.spot == .floor {
      // 縦向きは、床の物を小さくする。
      if size.height > size.width {
        node.size = CGSize(width: side * 0.62, height: side * 0.62)
      }
      // 床の物は、おもちゃばこ（左）とたんす（右）の あいだに おさめ、家具に かぶらないようにする。
      let half = node.size.width * content.width / 2
      let gap: CGFloat = 12
      let left = Self.toyBoxCenterX(size) + Self.toyBoxSide(size) / 2 + gap + half
      let right = Self.closetCenterX(size) - Self.closetSide(size) / 2 - gap - half
      x = slot.x < 0.5 ? max(x, left) : min(x, right)
    }
    if thing.spot == .wall {
      y = min(y, size.height - Self.topControlBand - node.size.height / 2)
    }
    node.position = CGPoint(x: x, y: y)
    // 床の物は、手前（下）ほど前に描く。棚と壁の物は、床の物と主人公より奥。
    node.zPosition = thing.spot == .floor ? 10 - CGFloat(slot.y) * 10 : 1
    return node
  }

  /// 物を つつくと、はずんで、名前を言う（§3.4）。入れ物を開いているあいだは、おもちゃばこにしまう（D233）。
  /// 押せる範囲は、絵の半分と 52pt の大きいほう。重なったら、近いほう。
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    guard let point = touches.first?.location(in: self) else { return }
    // 入れ物を開いているあいだは、ステッカーが重なった物も しまえる（D233）。
    if toyMode, tapThing(at: point) { return }
    if tapSticker(at: point) { return }
    // ステッカーを貼る・はがす あいだは、物は つつけない。
    if stickerMode { return }
    _ = tapThing(at: point)
  }

  private func tapThing(at point: CGPoint) -> Bool {
    var best: (thing: Thing, node: SKSpriteNode, distance: CGFloat)?
    for thing in things {
      guard let node = thingNodes[thing.object.id] else { continue }
      let frame = node.frame
      let reach = max(max(frame.width, frame.height) / 2, 52)
      let dx = abs(frame.midX - point.x)
      let dy = abs(frame.midY - point.y)
      guard dx <= reach, dy <= reach else { continue }
      let distance = hypot(dx, dy)
      if let current = best, current.distance <= distance { continue }
      best = (thing, node, distance)
    }
    guard let hit = best else { return false }
    if toyMode {
      onToyPutAway?(hit.thing.object.id)
      if !toyPutSpoken {
        toyPutSpoken = true
        VoicePlayer.shared.speak(.toyBoxPut)
      }
      return true
    }
    if !reduceMotion { HouseMotion.bounce(hit.node) }
    VoicePlayer.shared.speak(hit.thing.object.baseWord)
    return true
  }

  // MARK: 主人公

  private var home: CGPoint {
    CGPoint(x: size.width * CGFloat(HouseLayout.homeX), y: size.height * CGFloat(HouseLayout.homeY))
  }

  /// 主人公は ラグの上にいて、数秒ごとに 物のところへ はねていって使う。
  private func addHero(_ placed: [(thing: Thing, node: SKSpriteNode, slot: HouseSlot)]) {
    guard let poses = HouseMotion.poses(for: mainCharacter) else { return }
    let h = size.height
    let w = size.width
    let hero = SKSpriteNode(texture: poses.normal)
    let heroSide = objectSize * 0.85
    hero.size = CGSize(width: heroSide, height: heroSide)
    hero.anchorPoint = CGPoint(x: 0.5, y: 0.04)
    hero.name = "hero"
    hero.position = home
    hero.zPosition = 10 - (home.y / h) * 10 + 0.5
    addChild(hero)
    heroNode = hero
    guard !reduceMotion, !placed.isEmpty else { return }

    func travel(to point: CGPoint, from start: CGPoint, z: CGFloat? = nil) -> [SKAction] {
      let distance = hypot(point.x - start.x, point.y - start.y)
      guard distance > 1 else { return [] }
      let duration = max(0.5, Double(distance) / 420)
      let arc = SKAction.sequence([
        .moveBy(x: 0, y: h * 0.07, duration: duration / 2),
        .moveBy(x: 0, y: -h * 0.07, duration: duration / 2),
      ])
      let move = SKAction.move(to: point, duration: duration)
      move.timingMode = .easeInEaseOut
      let depth = z ?? (10 - (point.y / h) * 10 + 0.5)
      return [
        .scaleX(to: point.x < start.x ? -1 : 1, duration: 0.1),
        .run { [weak hero] in hero?.zPosition = max(hero?.zPosition ?? 0, depth) },
        .group([move, arc]),
        .run { [weak hero] in hero?.zPosition = depth },
      ]
    }

    // 動くのは ときどき（ずっと動いていると落ち着かない。D222）。
    var script: [SKAction] = [.wait(forDuration: 3)]
    var current = home
    // 新しい物から順に回る（置き場所の番号ではなく、手に入れた時間の順）。
    for item in placed.sorted(by: { $0.thing.object.date > $1.thing.object.date }) {
      guard let use = HouseLayout.use(for: item.thing.object.baseWord) else { continue }
      let node = item.node
      let content = WordArt.contentFrame(word: item.thing.object.baseWord)
      let thingX = node.position.x
      // 立つ場所: 床の物は、部屋の真ん中の側の となり。棚・壁の物は、その下の床（床の物の間）。
      let beside: CGPoint
      if item.thing.spot == .floor {
        let towardCentre: CGFloat = thingX < w / 2 ? 1 : -1
        beside = CGPoint(
          x: thingX + towardCentre * (node.size.width * content.width * 0.5 + heroSide * 0.42),
          y: node.position.y - h * 0.03)
      } else {
        beside = CGPoint(x: min(max(thingX, w * 0.38), w * 0.62), y: h * 0.2)
      }
      script += travel(to: beside, from: current)
      current = beside
      script.append(.scaleX(to: thingX < beside.x ? -1 : 1, duration: 0.1))
      var after: [SKAction] = []
      switch use {
      case .sit:
        // いすの 座るところへ とびのる。
        let seat = HouseMotion.point(in: node, x: 0.508, yFromTop: 0.523)
        let target = CGPoint(x: seat.x, y: seat.y - heroSide * 0.1)
        script += travel(to: target, from: current, z: node.zPosition + 0.5)
        script.append(.scaleX(to: 1, duration: 0.1))
        after = travel(to: beside, from: target)
      case .sleep:
        // ふとんに もぐって ねむる（D222）。横になって、頭を まくら（左）に、体は かけぶとんの下に。
        let blanket = Self.addBlanket(over: node)
        let bed = HouseMotion.point(in: node, x: 0.84, yFromTop: 0.6)
        script += travel(to: bed, from: current, z: node.zPosition + 0.5)
        script.append(.scaleX(to: 1, duration: 0.1))
        script.append(
          .group([.rotate(toAngle: .pi / 2, duration: 0.25), .scale(to: 0.75, duration: 0.25)]))
        script.append(.run { [weak blanket] in blanket?.run(.fadeIn(withDuration: 0.2)) })
        after =
          [
            .run { [weak blanket] in blanket?.run(.fadeOut(withDuration: 0.2)) },
            .group([.rotate(toAngle: 0, duration: 0.2), .scale(to: 1, duration: 0.2)]),
          ] + travel(to: beside, from: bed)
      default: break
      }
      script.append(
        .run { [weak hero, weak node] in
          guard let hero, let node else { return }
          HouseMotion.play(use, hero: hero, thing: node, poses: poses, content: content)
        })
      script.append(.wait(forDuration: HouseMotion.duration(of: use) + 0.2))
      script += after
      // ラグに もどって、ひとやすみ。
      script += travel(to: home, from: current)
      current = home
      script.append(.scaleX(to: 1, duration: 0.1))
      script.append(.wait(forDuration: 7))
    }
    guard script.count > 1 else { return }
    hero.run(.repeatForever(.sequence(script)), withKey: "script")
  }

  /// ふとんの かけぶとん（絵の右がわ）だけを切り出して、ふとんの上に重ねる。ねむるあいだだけ見せ、主人公の体を かくす。
  private static func addBlanket(over futon: SKSpriteNode) -> SKSpriteNode? {
    guard let texture = futon.texture else { return nil }
    let from: CGFloat = 0.42
    let blanket = SKSpriteNode(
      texture: SKTexture(rect: CGRect(x: from, y: 0, width: 1 - from, height: 1), in: texture))
    blanket.size = CGSize(width: futon.size.width * (1 - from), height: futon.size.height)
    blanket.position = CGPoint(
      x: ((from + 1) / 2 - futon.anchorPoint.x) * futon.size.width,
      y: (0.5 - futon.anchorPoint.y) * futon.size.height)
    // 主人公（ふとん +0.5）より手前。
    blanket.zPosition = 1
    blanket.alpha = 0
    futon.addChild(blanket)
    return blanket
  }
}

// MARK: おもちゃばこの入れ物（D233）

extension HouseScene {
  /// 入れ物を開く・閉じる。閉じるとき、部屋を作り直して 物が もとにもどる。
  func setToyMode(_ on: Bool) {
    guard on != toyMode else { return }
    toyMode = on
    toyPutSpoken = false
    if on {
      for (index, thing) in things.enumerated() {
        if let node = thingNodes[thing.object.id] {
          stopMoving(node)
          wiggle(node, index: index)
        }
      }
      // 主人公も止めて、ラグの上の ふつうの絵へ（しまった いすに すわる、などを起こさない）。
      if let hero = heroNode {
        stopMoving(hero)
        hero.position = home
        hero.zPosition = 10 - (home.y / size.height) * 10 + 0.5
        hero.setScale(1)
        if let poses = HouseMotion.poses(for: mainCharacter) { hero.texture = poses.normal }
      }
    } else {
      rebuild()
    }
  }

  /// 動きを止める。向き変えの途中で止まっても細くならないよう、横の大きさを縦に そろえる。
  private func stopMoving(_ node: SKNode) {
    node.removeAllActions()
    node.zRotation = 0
    node.xScale = (node.xScale < 0 ? -1 : 1) * abs(node.yScale)
  }

  private func wiggle(_ node: SKNode, index: Int) {
    guard !reduceMotion else { return }
    let angle: CGFloat = 0.05
    let sway = SKAction.sequence([
      .rotate(toAngle: angle, duration: 0.25), .rotate(toAngle: -angle, duration: 0.5),
      .rotate(toAngle: 0, duration: 0.25),
    ])
    sway.timingMode = .easeInEaseOut
    node.run(
      .sequence([.wait(forDuration: Double(index % 5) * 0.09), .repeatForever(sway)]),
      withKey: "toyWiggle")
  }

  /// 入れ物を開いているあいだの出し入れを、その物のノードだけ足し引きして反映する。
  fileprivate func applyToyChange(_ next: [Thing]) -> Bool {
    let oldIDs = Set(things.map(\.object.id))
    let newIDs = Set(next.map(\.object.id))
    for id in oldIDs.subtracting(newIDs) {
      if let node = thingNodes.removeValue(forKey: id) { flyAway(node) }
    }
    things = next
    for (index, thing) in next.enumerated() where !oldIDs.contains(thing.object.id) {
      let slots = HouseLayout.slots(thing.spot)
      guard slots.indices.contains(thing.slot) else { continue }
      let node = makeThing(thing, slot: slots[thing.slot])
      addChild(node)
      thingNodes[thing.object.id] = node
      guard !reduceMotion else { continue }
      let rest = node.xScale
      node.setScale(0.2 * rest)
      let grow = SKAction.scale(to: 1.12 * rest, duration: 0.15)
      grow.timingMode = .easeOut
      node.run(
        .sequence([
          grow, .scale(to: rest, duration: 0.1),
          .run { [weak self, weak node] in
            guard let self, let node, self.toyMode else { return }
            self.wiggle(node, index: index)
          },
        ]))
    }
    return true
  }

  /// しまわれた物: 弧をえがいて、入れ物（画面の左下）へ入る。
  private func flyAway(_ node: SKSpriteNode) {
    node.name = nil
    node.removeAllActions()
    node.zRotation = 0
    node.zPosition = 70
    guard !reduceMotion else {
      node.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()]))
      return
    }
    let start = node.position
    let end = CGPoint(x: size.width * 0.12, y: size.height * 0.05)
    let path = CGMutablePath()
    path.move(to: start)
    path.addQuadCurve(
      to: end,
      control: CGPoint(x: (start.x + end.x) / 2, y: max(start.y, end.y) + size.height * 0.25))
    let fly = SKAction.follow(path, asOffset: false, orientToPath: false, duration: 0.5)
    fly.timingMode = .easeInEaseOut
    let shrink = SKAction.sequence([.wait(forDuration: 0.2), .scale(to: 0.25, duration: 0.3)])
    let fade = SKAction.sequence([.wait(forDuration: 0.35), .fadeOut(withDuration: 0.15)])
    node.run(.sequence([.group([fly, shrink, fade]), .removeFromParent()]))
  }
}
