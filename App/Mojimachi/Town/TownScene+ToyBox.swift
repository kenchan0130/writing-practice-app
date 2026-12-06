import ContentModel
import PracticeKit
import SoundKit
import SpriteKit
import UIKit

/// おもちゃばこの入れ物を開いているあいだの、まちの動き（D233）。
/// 出ている物は止まって小さくゆれる。ゆれている物を押すと、弧をえがいて入れ物へ入る。
/// 入れ物の物を押すと、まちに ぽんと出る。出し入れは その物のノードだけ足し引きし、
/// まちを作り直すのは、入れ物を閉じたとき1回だけ。
/// 閉じているときに物を押すと、いえと同じく はずんで、名前を言う。
extension TownScene {
  private static let wiggleKey = "toyWiggle"

  /// まちに出ている物ぜんぶ。
  var thingObjects: [PlacedObject] {
    townObjects + sceneryObjects + swimObjects + playObjects.map(\.object)
      + festiveObjects.map(\.object)
  }

  /// 入れ物を開く・閉じる。閉じるとき、まちを作り直して 物が動き出す。
  func setToyMode(_ on: Bool) {
    guard on != toyMode else { return }
    toyMode = on
    toyPutSpoken = false
    if on {
      applyToyWiggle()
    } else {
      rebuildTown()
    }
  }

  /// 出ている物を止めて、小さくゆらす（「動きを減らす」なら 止めるだけ）。
  func applyToyWiggle() {
    guard let world = childNode(withName: "world") else { return }
    for (index, object) in thingObjects.enumerated() {
      guard let node = world.childNode(withName: object.id.uuidString) else { continue }
      stopMoving(node)
      wiggle(node, index: index)
    }
    // こうえんの主人公も止めて、はじめの場所・ふつうの絵へ。
    if let player = playerNode, let rest = playerRest {
      stopMoving(player)
      player.position = rest.position
      player.xScale = rest.xScale
      player.zPosition = rest.zPosition
      player.texture = rest.texture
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
      withKey: Self.wiggleKey)
  }

  // MARK: 押す

  /// 物を押した。入れ物を開いているあいだは しまう。閉じているときは、はずんで名前を言う。
  /// 押せる範囲は、絵の半分と 52pt の大きいほう。重なったら、近いほう。
  func tapThing(at point: CGPoint) -> Bool {
    guard let world = childNode(withName: "world") else { return false }
    var best: (object: PlacedObject, node: SKSpriteNode, distance: CGFloat)?
    for object in thingObjects {
      guard let node = world.childNode(withName: object.id.uuidString) as? SKSpriteNode else {
        continue
      }
      let frame = node.frame
      let reach = max(max(frame.width, frame.height) / 2, 52)
      let dx = abs(frame.midX - point.x)
      let dy = abs(frame.midY - point.y)
      guard dx <= reach, dy <= reach else { continue }
      let distance = hypot(dx, dy)
      if let current = best, current.distance <= distance { continue }
      best = (object, node, distance)
    }
    guard let hit = best else { return false }
    SoundPlayer.shared.play(.tap)
    if toyMode {
      onToyPutAway?(hit.object.id)
      if !toyPutSpoken {
        toyPutSpoken = true
        VoicePlayer.shared.speak(.toyBoxPut)
      }
      return true
    }
    // 向きを変えない はずみ（上へ moveBy。左向きの物が 右向きに ならない）。
    if !reduceMotion { HouseMotion.bounce(hit.node) }
    VoicePlayer.shared.speak(hit.object.baseWord)
    // 転がる物は、押すと転がる（D133）。
    if rollers.contains(where: { $0.node === hit.node }) { _ = tapRoller(at: point) }
    return true
  }

  // MARK: 出し入れ

  /// 入れ物を開いているあいだの出し入れを、その物のノードだけ足し引きして反映する。
  /// うまくできないとき（水べ・こうえん・飾りが まだ無いのに、その物が増えるなど）は false を返し、
  /// 呼ぶ側が まちを作り直す。
  func applyToyChange(
    roaming: [PlacedObject], scenery: [PlacedObject], swimmers: [PlacedObject],
    playing: [(object: PlacedObject, ordinal: Int)],
    festive: [(object: PlacedObject, ordinal: Int)]
  ) -> Bool {
    guard let world = childNode(withName: "world"), let plan = currentPlan else { return false }
    let before = Set(thingObjects.map(\.id))
    let oldRoaming = Set(townObjects.map(\.id))
    let oldScenery = Set(sceneryObjects.map(\.id))
    let oldSwim = Set(swimObjects.map(\.id))
    let oldPlay = Set(playObjects.map(\.object.id))
    let oldFestive = Set(festiveObjects.map(\.object.id))
    let addedPlay = playing.filter { !oldPlay.contains($0.object.id) }
    let addedFestive = festive.filter { !oldFestive.contains($0.object.id) }
    // 水べ・こうえん・飾りが まだ無いのに、その物が増えるときは、作り直す。
    if swimmers.contains(where: { !oldSwim.contains($0.id) }), plan.water == nil { return false }
    if !addedPlay.isEmpty, plan.park == nil { return false }
    if !addedFestive.isEmpty, festiveObjects.isEmpty { return false }

    let newObjects =
      roaming + scenery + swimmers + playing.map(\.object) + festive.map(\.object)
    let after = Set(newObjects.map(\.id))
    // 1. しまわれた物は、弧をえがいて入れ物へ。
    for id in before.subtracting(after) {
      if let node = world.childNode(withName: id.uuidString) as? SKSpriteNode {
        flyAway(node)
        rollers.removeAll { $0.node === node }
      }
    }
    townObjects = roaming
    sceneryObjects = scenery
    swimObjects = swimmers
    playObjects = playing
    festiveObjects = festive

    // 2. 出てきた物は、ぽんと出る。
    let objectSize = unit * 0.23
    let fresh = TownLayout.make(
      roles: roaming.map { Self.role(of: $0.kind) }, scenery: scenery.count,
      swimmers: swimmers.count, playthings: playing.count, screenWidth: Double(viewWidth),
      objectWidth: Double(objectSize))
    // 数が変わると、まちの はば・こうえんの有無が変わるので、いまのまちの左はしに合わせてずらす。
    let shift = CGFloat(plan.landMinX - fresh.landMinX)
    let landMin = CGFloat(plan.landMinX)
    let landMax = CGFloat(plan.landMinX + plan.landWidth)
    func landX(_ x: CGFloat, margin: CGFloat) -> CGFloat {
      min(max(x + shift, landMin + margin), max(landMax - margin, landMin + margin))
    }
    for (index, object) in roaming.enumerated() where !oldRoaming.contains(object.id) {
      guard fresh.slots.indices.contains(index) else { continue }
      let node = makeObject(object, slot: fresh.slots[index], objectSize: objectSize)
      node.position.x = landX(node.position.x, margin: node.size.width / 2)
      popIn(node, in: world, index: index)
    }
    for (index, object) in scenery.enumerated() where !oldScenery.contains(object.id) {
      guard fresh.scenery.indices.contains(index) else { continue }
      let node = makeScenery(object, place: fresh.scenery[index], objectSize: objectSize)
      node.position.x = landX(node.position.x, margin: node.size.width / 2)
      // 転がる物にはしない（入れ物を開いているあいだは 止まっている）。
      rollers.removeAll { $0.node === node }
      world.addChild(node)
      if !WordArt.sways(object.baseWord) { wiggle(node, index: index) }
    }
    let waterShift = CGFloat(
      (plan.landMinX + plan.landWidth) - (fresh.landMinX + fresh.landWidth))
    for (index, object) in swimmers.enumerated() where !oldSwim.contains(object.id) {
      guard fresh.swimSlots.indices.contains(index), let water = plan.water else { continue }
      let node = makeSwimmer(object, slot: fresh.swimSlots[index], objectSize: objectSize)
      node.position.x = min(
        max(node.position.x + waterShift, CGFloat(water.swimMinX)), CGFloat(water.maxX))
      popIn(node, in: world, index: index)
    }
    for item in addedPlay {
      let slotIndex = TownLayout.parkSlotIndex(ordinal: item.ordinal)
      guard plan.parkSlots.indices.contains(slotIndex) else { continue }
      let node = makePlayThing(
        item.object, slot: plan.parkSlots[slotIndex], objectSize: objectSize)
      popIn(node, in: world, index: item.ordinal)
    }
    if !addedFestive.isEmpty {
      let area = FestiveLayout.area(
        landMinX: plan.landMinX, landWidth: plan.landWidth, screenWidth: Double(viewWidth))
      for item in addedFestive {
        guard let style = FestiveLayout.style(for: item.object.baseWord) else { continue }
        addFestive(
          item.object, spot: FestiveLayout.spot(index: item.ordinal, style: style, in: area),
          to: world, objectSize: objectSize)
        if let node = world.childNode(withName: item.object.id.uuidString) {
          stopMoving(node)
          wiggle(node, index: item.ordinal)
        }
      }
    }
    return true
  }

  /// 出てきた物を まちに置き、止めて ぽんと大きくなってから ゆらす。
  private func popIn(_ node: SKSpriteNode, in world: SKNode, index: Int) {
    node.removeAllActions()
    world.addChild(node)
    guard !reduceMotion else { return }
    node.setScale(0.2)
    let grow = SKAction.scale(to: 1.12, duration: 0.15)
    grow.timingMode = .easeOut
    let settle = SKAction.scale(to: 1, duration: 0.1)
    node.run(
      .sequence([
        grow, settle,
        .run { [weak self, weak node] in
          guard let self, let node, self.toyMode else { return }
          self.wiggle(node, index: index)
        },
      ]))
  }

  /// しまわれた物: 弧をえがいて、入れ物（見えている画面の左下）へ入る。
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
    let end = CGPoint(
      x: cameraNode.position.x - viewWidth / 2 + viewWidth * 0.12,
      y: cameraBottom + viewHeight * 0.05)
    let path = CGMutablePath()
    path.move(to: start)
    path.addQuadCurve(
      to: end,
      control: CGPoint(x: (start.x + end.x) / 2, y: max(start.y, end.y) + viewHeight * 0.25))
    let fly = SKAction.follow(path, asOffset: false, orientToPath: false, duration: 0.5)
    fly.timingMode = .easeInEaseOut
    let shrink = SKAction.sequence([.wait(forDuration: 0.2), .scale(to: 0.25, duration: 0.3)])
    let fade = SKAction.sequence([.wait(forDuration: 0.35), .fadeOut(withDuration: 0.15)])
    node.run(.sequence([.group([fly, shrink, fade]), .removeFromParent()]))
  }
}
