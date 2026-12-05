import PracticeKit
import SpriteKit
import UIKit

/// まちの中の、キャラクターのいえ（§3.1・§3.4・D213）。
/// いえの絵を おすと、いえの なかへ入る。「ここを おすよ」と分かるよう、はじめの数回は、
/// 玄関が ぽわんと光って、いえが はねる。
extension TownScene {
  private static let houseEnteredKey = "houseEnteredCount"
  /// 光って知らせる回数（いえに入った回数が、これより少ないあいだ）。
  private static let hintTimes = 3

  /// いえに入った回数（いえの絵を押したときも、いえのタブで入ったときも数える。確かめ用の起動では、数えない）。
  private static var enteredCount: Int {
    UserDefaults.standard.integer(forKey: houseEnteredKey)
  }

  /// いえに入った、と数える（光る知らせを やめていくため）。
  static func countHouseEntered() {
    guard !UITesting.isOn else { return }
    UserDefaults.standard.set(enteredCount + 1, forKey: houseEnteredKey)
  }

  /// いえの絵の大きさ。
  var houseSide: CGFloat { min(unit * 0.62, max(unit * 0.3, houseWidth * 1.15)) }
  private var houseWidth: CGFloat { unit * 0.23 * 2.6 }

  func addCharacterHouse(to world: SKNode, area: HouseArea) {
    houseNode = nil
    guard layer == .town else { return }
    let side = houseSide
    let node = SKNode()
    node.name = "characterHouse"
    node.position = CGPoint(x: CGFloat(area.centerX), y: size.height * 0.3)
    node.zPosition = -36
    let sprite = SKSpriteNode(
      texture: WordArt.image(asset: "place-ie", size: 640).map(SKTexture.init(image:)))
    sprite.size = CGSize(width: side, height: side)
    sprite.anchorPoint = CGPoint(x: 0.5, y: 0.1)
    node.addChild(sprite)
    // 玄関（絵の 真ん中、下から 28%）。
    let door = CGPoint(x: 0, y: side * (0.277 - 0.1))
    if canEnterHouse, Self.enteredCount < Self.hintTimes, !reduceMotion {
      let glow = SKShapeNode(ellipseOf: CGSize(width: side * 0.34, height: side * 0.4))
      glow.position = door
      glow.fillColor = UIColor(red: 1, green: 0.92, blue: 0.4, alpha: 0.75)
      glow.strokeColor = .clear
      glow.zPosition = 1
      glow.run(
        .repeatForever(
          .sequence([
            .group([.fadeAlpha(to: 0.15, duration: 0.7), .scale(to: 0.85, duration: 0.7)]),
            .group([.fadeAlpha(to: 0.9, duration: 0.7), .scale(to: 1.15, duration: 0.7)]),
          ])))
      node.addChild(glow)
      // 玄関の上で ぴょこぴょこ はねる「ここ」の しるし。
      let mark = SKShapeNode(path: Self.arrowPath(width: side * 0.1))
      mark.fillColor = UIColor(red: 1, green: 0.62, blue: 0.2, alpha: 1)
      mark.strokeColor = Self.outline
      mark.lineWidth = 4
      mark.position = CGPoint(x: 0, y: side * 0.78)
      mark.zPosition = 2
      mark.run(
        .repeatForever(
          .sequence([.moveBy(x: 0, y: 18, duration: 0.4), .moveBy(x: 0, y: -18, duration: 0.4)])))
      node.addChild(mark)
      node.run(
        .repeatForever(
          .sequence([
            .wait(forDuration: 3),
            .scale(to: 1.05, duration: 0.15), .scale(to: 0.98, duration: 0.15),
            .scale(to: 1, duration: 0.15),
          ])), withKey: "hint")
    }
    world.addChild(node)
    houseNode = node
  }

  private static func arrowPath(width: CGFloat) -> CGPath {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: -width * 0.5, y: width * 0.5))
    path.addLine(to: CGPoint(x: width * 0.5, y: width * 0.5))
    path.addLine(to: CGPoint(x: 0, y: -width * 0.4))
    path.closeSubpath()
    return path
  }

  /// いえを押した。はねてから、いえの なかへ。ステッカーを貼る・はがす あいだは、入らない。
  func tapHouse(at point: CGPoint) -> Bool {
    guard canEnterHouse, !stickerMode, let node = houseNode else { return false }
    let side = houseSide
    let local = convert(point, to: node)
    guard abs(local.x) <= side * 0.5, local.y >= -side * 0.1, local.y <= side * 0.85 else {
      return false
    }
    SoundPlayer.shared.play(.tap)
    node.removeAction(forKey: "hint")
    let enter = SKAction.run { [weak self] in self?.onEnterHouse?() }
    if reduceMotion {
      node.run(enter)
    } else {
      node.run(
        .sequence([
          .scale(to: 1.1, duration: 0.1), .scale(to: 0.96, duration: 0.1),
          .scale(to: 1, duration: 0.08), enter,
        ]))
    }
    return true
  }
}
