import AppKit
// 好きな SVG を並べた確かめ用の一覧の画像を作る（Mac だけ）。
// 使い方: ./sheetfiles <出す PNG> <1つの大きさ> <列の数> a.svg b.svg ...   （ファイル名の頭を ラベル にする）
let a = CommandLine.arguments
let out = a[1], cell = Int(a[2])!, cols = Int(a[3])!
let files = Array(a[4...])
let lab = 40, gap = 16
let rows = (files.count + cols - 1) / cols
let W = gap + cols * (cell + gap), H = gap + rows * (cell + lab + gap)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(red: 1, green: 0.965, blue: 0.878, alpha: 1).set()
NSRect(x: 0, y: 0, width: W, height: H).fill()
let para = NSMutableParagraphStyle(); para.alignment = .center
let attr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: NSColor(red: 0.29, green: 0.2, blue: 0.16, alpha: 1), .paragraphStyle: para]
for (i, f) in files.enumerated() {
  let c = i % cols, r = i / cols
  let x = gap + c * (cell + gap)
  let y = H - gap - (r + 1) * (cell + lab + gap) + gap + lab
  NSColor.white.withAlphaComponent(0.5).set()
  NSRect(x: x, y: y, width: cell, height: cell).fill()
  if let img = NSImage(contentsOfFile: f) { img.draw(in: NSRect(x: x, y: y, width: cell, height: cell)) }
  let name = ((f as NSString).lastPathComponent as NSString).deletingPathExtension
  (name as NSString).draw(in: NSRect(x: x, y: y - lab, width: cell, height: lab - 8), withAttributes: attr)
}
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
