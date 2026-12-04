import AppKit
import ImageIO

// 絵の PNG を 256 色にする（D206）。人の目では見分けられない（PSNR 60dB 以上）。
// 使い方: quantize_png <in.png> <out.png>   または   quantize_png  （標準入力に「in<タブ>out」を1行ずつ）
// メディアンカット（アルファも含めて切る）、ディザなし、透明はそのまま。
// 毎回まったく同じ PNG ができるよう、色は並べ直してから切る（辞書の並びは実行ごとに変わるため）。
// アルファの形のまま（事前乗算）の RGBA で書く。Assets.car の中では、色が少ないほど小さく縮む（可逆のまま）。

let colorCount = 256

func quantize(_ input: String, _ output: String) {
  guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: input) as CFURL, nil),
    let cg = CGImageSourceCreateImageAtIndex(source, 0, nil)
  else { fatalError("load \(input)") }
  let w = cg.width
  let h = cg.height
  var px = [UInt8](repeating: 0, count: w * h * 4)
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  let ctx = CGContext(
    data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
  var counts: [UInt32: Int] = [:]
  px.withUnsafeBytes { b in
    let p = b.bindMemory(to: UInt32.self)
    for i in 0..<w * h { counts[p[i], default: 0] += 1 }
  }
  struct C {
    var v: [Int]
    var n: Int
    var key: UInt32
  }
  var cols = counts.map {
    C(
      v: [Int($0.key & 255), Int(($0.key >> 8) & 255), Int(($0.key >> 16) & 255), Int($0.key >> 24)],
      n: $0.value, key: $0.key)
  }
  cols.sort { $0.key < $1.key }
  var boxes: [[C]] = [cols]
  func range(_ b: [C]) -> (Int, Int) {
    var bestAx = 0
    var bestR = -1
    for ax in 0..<4 {
      var mn = 255
      var mx = 0
      for c in b {
        mn = min(mn, c.v[ax])
        mx = max(mx, c.v[ax])
      }
      if mx - mn > bestR {
        bestR = mx - mn
        bestAx = ax
      }
    }
    return (bestAx, bestR)
  }
  while boxes.count < colorCount {
    var bi = -1
    var bs = 0.0
    var bax = 0
    for (i, b) in boxes.enumerated() where b.count > 1 {
      let (ax, r) = range(b)
      let s = Double(r) * pow(Double(b.reduce(0) { $0 + $1.n }), 0.25)
      if s > bs {
        bs = s
        bi = i
        bax = ax
      }
    }
    if bi < 0 { break }
    // 同じ値のとき順番が変わらないよう、色の値でも並べる。
    let b = boxes[bi].sorted { $0.v[bax] != $1.v[bax] ? $0.v[bax] < $1.v[bax] : $0.key < $1.key }
    let tot = b.reduce(0) { $0 + $1.n }
    var acc = 0
    var cut = 1
    for (i, c) in b.enumerated() {
      acc += c.n
      if acc * 2 >= tot {
        cut = max(1, min(b.count - 1, i + 1))
        break
      }
    }
    boxes[bi] = Array(b[..<cut])
    boxes.append(Array(b[cut...]))
  }
  var pal: [[Int]] = boxes.map { b in
    let t = b.reduce(0) { $0 + $1.n }
    return (0..<4).map { ax in (b.reduce(0) { $0 + $1.v[ax] * $1.n } + t / 2) / t }
  }
  var map: [UInt32: Int] = [:]
  for round in 0..<4 {
    var sum = [[Int]](repeating: [0, 0, 0, 0, 0], count: pal.count)
    for c in cols {
      var bd = Int.max
      var bi = 0
      for (i, p) in pal.enumerated() {
        let d0 = c.v[0] - p[0]
        let d1 = c.v[1] - p[1]
        let d2 = c.v[2] - p[2]
        let d3 = c.v[3] - p[3]
        let d = d0 * d0 + d1 * d1 + d2 * d2 + d3 * d3
        if d < bd {
          bd = d
          bi = i
        }
      }
      map[c.key] = bi
      for k in 0..<4 { sum[bi][k] += c.v[k] * c.n }
      sum[bi][4] += c.n
    }
    if round < 3 {
      for i in 0..<pal.count where sum[i][4] > 0 {
        pal[i] = (0..<4).map { (sum[i][$0] + sum[i][4] / 2) / sum[i][4] }
      }
    }
  }
  var out = [UInt8](repeating: 0, count: w * h * 4)
  px.withUnsafeBytes { b in
    let p = b.bindMemory(to: UInt32.self)
    for i in 0..<w * h {
      let q = pal[map[p[i]]!]
      out[i * 4] = UInt8(q[0])
      out[i * 4 + 1] = UInt8(q[1])
      out[i * 4 + 2] = UInt8(q[2])
      out[i * 4 + 3] = UInt8(q[3])
    }
  }
  let octx = CGContext(
    data: &out, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  guard
    let dest = CGImageDestinationCreateWithURL(
      URL(fileURLWithPath: output) as CFURL, "public.png" as CFString, 1, nil)
  else { fatalError("write \(output)") }
  CGImageDestinationAddImage(dest, octx.makeImage()!, [:] as CFDictionary)
  guard CGImageDestinationFinalize(dest) else { fatalError("finalize \(output)") }
}

let a = CommandLine.arguments
if a.count >= 3 {
  quantize(a[1], a[2])
} else {
  while let line = readLine() {
    let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
    if parts.count == 2 { quantize(parts[0], parts[1]) }
  }
}
