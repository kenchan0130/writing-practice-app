import PracticeKit
import SpriteKit
import UIKit

/// まちの中の、キャラクターのいえ（§3.1・§3.4・D213）。
/// いえの絵を おすと、いえの なかへ入る。「ここを おすよ」と分かるよう、はじめの数回は、
/// 玄関が ぽわんと光って、いえが はねる。
extension TownScene {
  private static let houseEnteredKey = "houseEnteredCount"
  /// 光って知らせる回数（いえに入った回数が、これより少ないあいだ）。
  static let hintTimes = 3

  /// いえに入った回数（いえの絵を押したときも、いえのタブで入ったときも数える。確かめ用の起動では、数えない）。
  static var enteredCount: Int {
    UserDefaults.standard.integer(forKey: houseEnteredKey)
  }

  /// いえに入った、と数える（光る知らせを やめていくため）。
  static func countHouseEntered() {
    guard !UITesting.isOn else { return }
    UserDefaults.standard.set(enteredCount + 1, forKey: houseEnteredKey)
  }

  /// いえの絵の大きさ。
  var houseSide: CGFloat { min(unit * 0.62, max(unit * 0.3, houseWidth * 1.15)) }
  private var houseWidth: CGFloat { unit * 0.23 * 2.9 }

  func addCharacterHouse(to world: SKNode, area: HouseArea) {
    houseNode = nil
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
      // 玄関のあかり: ふちのぼけた小さな丸が、そっと明るくなったり暗くなったりする（D219）。
      let glow = SKSpriteNode(texture: Self.glowTexture)
      glow.size = CGSize(width: side * 0.3, height: side * 0.36)
      glow.position = door
      glow.blendMode = .add
      glow.zPosition = 1
      glow.alpha = 0.35
      glow.run(
        .repeatForever(
          .sequence([
            .group([.fadeAlpha(to: 0.8, duration: 0.9), .scale(to: 1.08, duration: 0.9)]),
            .group([.fadeAlpha(to: 0.3, duration: 0.9), .scale(to: 0.94, duration: 0.9)]),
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

  /// ふちが ぼけた、やわらかい あかりの絵（まんなかが黄色で、まわりへ消える）。
  private static let glowTexture: SKTexture = {
    let side: CGFloat = 128
    let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
      let colors = [
        UIColor(red: 1, green: 0.93, blue: 0.5, alpha: 1).cgColor,
        UIColor(red: 1, green: 0.85, blue: 0.35, alpha: 0).cgColor,
      ]
      guard
        let gradient = CGGradient(
          colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])
      else { return }
      let center = CGPoint(x: side / 2, y: side / 2)
      context.cgContext.drawRadialGradient(
        gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: side / 2,
        options: [])
    }
    return SKTexture(image: image)
  }()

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
