import AppKit
import ImageIO

// SVG を、アプリの Assets.xcassets に入れる 2x の PNG にする（D206）。
// 使い方: render_png <px> <svg> <png>   または   render_png  （標準入力に「px<タブ>svg<タブ>png」を1行ずつ）
// 同じ SVG からは、毎回まったく同じバイト列の PNG ができる（余計な情報を入れない）。
// 描くエンジンは render.swift と同じ（CoreSVG）。透明な所はそのまま、sRGB、事前乗算アルファ。

func render(_ svg: String, _ png: String, _ px: Int) {
  guard let img = NSImage(contentsOfFile: svg) else { fatalError("load \(svg)") }
  guard
    let ctx = CGContext(
      data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
  else { fatalError("context") }
  ctx.interpolationQuality = .high
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
  img.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
  NSGraphicsContext.restoreGraphicsState()
  guard let image = ctx.makeImage(),
    let dest = CGImageDestinationCreateWithURL(
      URL(fileURLWithPath: png) as CFURL, "public.png" as CFString, 1, nil)
  else { fatalError("write \(png)") }
  // 日付や作者などを入れない。
  CGImageDestinationAddImage(dest, image, [:] as CFDictionary)
  guard CGImageDestinationFinalize(dest) else { fatalError("finalize \(png)") }
}

let a = CommandLine.arguments
if a.count >= 4, let px = Int(a[1]) {
  render(a[2], a[3], px)
} else {
  while let line = readLine() {
    let parts = line.split(separator: "\t", maxSplits: 2).map(String.init)
    if parts.count == 3, let px = Int(parts[0]) { render(parts[1], parts[2], px) }
  }
}
