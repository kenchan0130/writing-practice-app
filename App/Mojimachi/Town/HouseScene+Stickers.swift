import SoundKit
import SpriteKit
import UIKit

/// いえの なかに貼るステッカー（§3.3・D54・D213）。かべ・ゆか・かぐ、どこにでも貼れる。
/// 位置は、部屋の幅と高さに対する割合（`TownSticker.x`・`y`。0 = 左・下、1 = 右・上）。
/// 貼り方・はがし方は、まちと同じ（`TownScene+Stickers.swift`）。
extension HouseScene {
  private static let prefix = "sticker:"

  var stickerSide: CGFloat { max(unit * 0.17, 76) }

  private func point(of sticker: TownSticker) -> CGPoint {
    let half = stickerSide / 2
    return CGPoint(
      x: min(max(CGFloat(sticker.x) * size.width, half), max(size.width - half, half)),
      y: min(max(CGFloat(sticker.y) * size.height, half), max(size.height - half, half)))
  }

  /// 画面の点（SpriteView の中の座標）を、ステッカーの位置にする。
  func stickerSpot(viewPoint: CGPoint) -> (x: Double, y: Double) {
    let point = convertPoint(fromView: viewPoint)
    return (
      Double(min(max(point.x / max(size.width, 1), 0), 1)),
      Double(min(max(point.y / max(size.height, 1), 0), 1))
    )
  }

  /// 押して貼るときの場所: かべの、あいている所（貼ってある数で少しずつ ずらす）。
  func defaultStickerSpot(index: Int) -> (x: Double, y: Double) {
    let column = Double(index % 4)
    let row = Double((index / 4) % 3)
    return (0.2 + column * 0.2, 0.62 + row * 0.12 + (index % 2 == 0 ? 0 : 0.04))
  }

  /// 貼ってあるステッカーを渡す。足りない分を足し、なくなった分を消す。
  func setStickers(_ list: [TownSticker]) {
    let before = houseStickers
    houseStickers = list
    let ids = Set(list.map(\.id))
    for node in children {
      guard let name = node.name, name.hasPrefix(Self.prefix),
        let id = UUID(uuidString: String(name.dropFirst(Self.prefix.count))), !ids.contains(id)
      else { continue }
      node.name = nil
      node.removeAllActions()
      node.run(
        .sequence([
          .group([
            .scale(to: 0.3, duration: reduceMotion ? 0.01 : 0.18),
            .fadeOut(withDuration: reduceMotion ? 0.01 : 0.18),
          ]),
          .removeFromParent(),
        ]))
    }
    for sticker in list {
      if let node = childNode(withName: Self.prefix + sticker.id.uuidString) {
        node.position = point(of: sticker)
      } else {
        addChild(makeSticker(sticker, pops: !before.contains { $0.id == sticker.id }))
      }
    }
  }

  /// 部屋を作り直したとき、貼ってあるステッカーを置き直す。
  func addStickers() {
    for sticker in houseStickers { addChild(makeSticker(sticker, pops: false)) }
  }

  private func makeSticker(_ sticker: TownSticker, pops: Bool) -> SKSpriteNode {
    let node = SKSpriteNode(
      texture: WordArt.texture(asset: StickerArt.assetName(sticker.sticker), size: 256))
    node.name = Self.prefix + sticker.id.uuidString
    node.size = CGSize(width: stickerSide, height: stickerSide)
    node.position = point(of: sticker)
    // 物・主人公（〜11）より手前。
    node.zPosition = 60
    node.zRotation = StickerArt.tilt(of: sticker.id)
    if pops, !reduceMotion {
      node.setScale(1.5)
      node.alpha = 0.4
      let press = SKAction.scale(to: 0.92, duration: 0.12)
      press.timingMode = .easeIn
      let settle = SKAction.scale(to: 1, duration: 0.14)
      settle.timingMode = .easeOut
      node.run(.group([.fadeIn(withDuration: 0.1), .sequence([press, settle])]))
    }
    if stickerMode { wiggle(node) }
    return node
  }

  func setStickerMode(_ on: Bool) {
    guard on != stickerMode else { return }
    stickerMode = on
    for node in children where node.name?.hasPrefix(Self.prefix) == true {
      node.removeAction(forKey: "wiggle")
      if on {
        wiggle(node)
      } else if let id = node.name.flatMap({
        UUID(uuidString: String($0.dropFirst(Self.prefix.count)))
      }) {
        node.zRotation = StickerArt.tilt(of: id)
      }
    }
  }

  private func wiggle(_ node: SKNode) {
    guard !reduceMotion else { return }
    let base = node.zRotation
    let action = SKAction.sequence([
      .rotate(toAngle: base + 0.07, duration: 0.35), .rotate(toAngle: base - 0.07, duration: 0.7),
      .rotate(toAngle: base, duration: 0.35),
    ])
    action.timingMode = .easeInEaseOut
    node.run(.repeatForever(action), withKey: "wiggle")
  }

  /// ステッカーを押した。貼る・はがす あいだ なら はがす。ふだんは、ぷるんと ゆれるだけ。
  func tapSticker(at point: CGPoint) -> Bool {
    let reach = max(stickerSide, StickerArt.minimumTarget) / 2
    let hits = children.compactMap { node -> (node: SKNode, id: UUID, distance: CGFloat)? in
      guard let name = node.name, name.hasPrefix(Self.prefix),
        let id = UUID(uuidString: String(name.dropFirst(Self.prefix.count)))
      else { return nil }
      let dx = abs(node.position.x - point.x)
      let dy = abs(node.position.y - point.y)
      guard dx <= reach, dy <= reach else { return nil }
      return (node, id, hypot(dx, dy))
    }
    guard let hit = hits.min(by: { $0.distance < $1.distance }) else { return false }
    SoundPlayer.shared.play(.tap)
    if stickerMode {
      onStickerPeel?(hit.id)
    } else if !reduceMotion {
      hit.node.run(
        .sequence([
          .scale(to: 1.18, duration: 0.1), .scale(to: 0.95, duration: 0.1),
          .scale(to: 1, duration: 0.1),
        ]))
    }
    return true
  }
}
