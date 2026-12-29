// Turns a picture into strokes for the Playground canvas. Works best on flat, cartoon-like pictures.
// Every colour area gets its outline first, then the biggest brush that fits, then smaller ones for what is left.
//   trace <picture> <width in points> <strokes.txt> <preview.png>     one stroke per line: brush paint x,y x,y ...
import AppKit
let args = CommandLine.arguments, src = NSImage(contentsOfFile: args[1])!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let Wp = Double(args[2])!, Hp = Wp * Double(src.height) / Double(src.width), S = 3.0, W = Int(Wp * S), H = Int(Hp * S)  // S pixels per point
let raw = UnsafeMutablePointer<UInt8>.allocate(capacity: W * H * 4), cs = CGColorSpace(name: CGColorSpace.sRGB)!
let c0 = CGContext(data: raw, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c0.interpolationQuality = .high; c0.draw(src, in: CGRect(x: 0, y: 0, width: W, height: H))
let hues: [(Double, Double)] = [(0, 0), (0.01, 0.75), (0.04, 0.7), (0.06, 0.5), (0.08, 0.7), (0.09, 0.4), (0.11, 0.6), (0.12, 0.3), (0.15, 0.55), (0.2, 0.35), (0.35, 0.25), (0.52, 0.25), (0.57, 0.6), (0.58, 0.35), (0.09, 0.85)]
let paints: [[Double]] = (0..<8).flatMap { v in hues.map { h, s in
  let b = Double(v) / 7 * 0.94 + 0.06
  func f(_ n: Double) -> Double { let k = (n + h * 6).truncatingRemainder(dividingBy: 6); return (b - b * s * max(0, min(k, 4 - k, 1))) * 255 }
  return [f(5), f(3), f(1)]
} }
func lab(_ c: [Double]) -> [Double] {
  let l = c.map { v -> Double in let u = v / 255; return u > 0.04045 ? pow((u + 0.055) / 1.055, 2.4) : u / 12.92 }
  let x = (0.4124 * l[0] + 0.3576 * l[1] + 0.1805 * l[2]) / 0.9505, y = 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2], z = (0.0193 * l[0] + 0.1192 * l[1] + 0.9505 * l[2]) / 1.089
  func g(_ t: Double) -> Double { t > 0.008856 ? cbrt(t) : 7.787 * t + 16.0 / 116 }
  return [116 * g(y) - 16, 500 * (g(x) - g(y)), 200 * (g(y) - g(z))]
}
let pl = paints.map(lab)
var cache: [Int: Int] = [:]
func nearest(_ r: Int, _ g: Int, _ b: Int, _ among: [Int]) -> Int {
  let q = lab([Double(r), Double(g), Double(b)]); return among.min { a, c in zip(pl[a], q).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) } < zip(pl[c], q).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) } }!
}
func label(_ among: [Int]) -> [Int] {
  cache = [:]
  return (0..<W * H).map { i in let r = Int(raw[i * 4]) & ~3, g = Int(raw[i * 4 + 1]) & ~3, b = Int(raw[i * 4 + 2]) & ~3, key = r << 16 | g << 8 | b
    if let k = cache[key] { return k }; let k = nearest(r, g, b, among); cache[key] = k; return k }
}
var lb = label(Array(paints.indices))
var hist = [Int](repeating: 0, count: paints.count); lb.forEach { hist[$0] += 1 }
var keep: [Int] = []  // the picture's main colours, near twins merged
for k in paints.indices.sorted(by: { hist[$0] > hist[$1] }) where hist[k] > W * H / 400 {
  if keep.allSatisfy({ q in sqrt(zip(pl[k], pl[q]).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) }) > 11 }) { keep.append(k) }
}
lb = label(keep)
// smooth away the in-between pixels along edges
for _ in 0..<5 { let o = lb
  for y in 2..<H - 2 { for x in 2..<W - 2 { var n: [Int: Int] = [:]
    for dy in stride(from: -2, through: 2, by: 1) { for dx in stride(from: -2, through: 2, by: 1) { n[o[(y + dy) * W + x + dx], default: 0] += 1 } }
    let top = n.max { $0.value < $1.value }!; if top.value > n[o[y * W + x]]! + 3 { lb[y * W + x] = top.key } } } }
// specks take the colour around them
do { var seen = [Bool](repeating: false, count: W * H)
  for i in 0..<W * H where !seen[i] {
    var blob = [i], n = 0, rim: [Int: Int] = [:]; seen[i] = true
    while n < blob.count { let j = blob[n]; n += 1; let x = j % W, y = j / W
      for (xx, yy) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where xx >= 0 && yy >= 0 && xx < W && yy < H { let q = yy * W + xx
        if lb[q] == lb[i] { if !seen[q] { seen[q] = true; blob.append(q) } } else { rim[lb[q], default: 0] += 1 } } }
    if Double(blob.count) < 5 * S * S, let to = rim.max(by: { $0.value < $1.value })?.key { blob.forEach { lb[$0] = to } }
  } }
let widths = [1.5, 3, 7, 16]
var lines: [String] = []
let sim = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
sim.setFillColor(.white); sim.fill(CGRect(x: 0, y: 0, width: W, height: H)); sim.translateBy(x: 0, y: CGFloat(H)); sim.scaleBy(x: S, y: -S); sim.setLineCap(.round); sim.setLineJoin(.round)
func add(_ b: Int, _ k: Int, _ p: [(Double, Double)]) {
  lines.append("\(b) \(k) " + p.map { String(format: "%.2f,%.2f", $0.0, $0.1) }.joined(separator: " "))
  let c = paints[k]; sim.setStrokeColor(red: c[0] / 255, green: c[1] / 255, blue: c[2] / 255, alpha: 1); sim.setLineWidth(widths[b])
  let q = CGMutablePath(); q.addLines(between: p.map { CGPoint(x: $0.0, y: $0.1) }); if p.count == 1 { q.addLine(to: q.currentPoint) }; sim.addPath(q); sim.strokePath()
}
let order = keep.sorted { pl[$0][0] > pl[$1][0] }  // light to dark, so the dark lines end up on top
do { let dark = order.last!; var y = 8.0; while y < Hp { add(3, dark, [(8, min(y, Hp - 8)), (Wp - 8, min(y, Hp - 8))]); y += 13 }; add(3, dark, [(8, Hp - 8), (Wp - 8, Hp - 8)]) }  // undercoat: gaps read as outlines
for k in order.dropLast() {
  var m = lb.map { $0 == k }, left = m
  var d = [Float](repeating: 0, count: W * H)  // distance to the edge of the area
  for i in 0..<W * H where m[i] { d[i] = 1e6 }
  func relax(_ x: Int, _ y: Int, _ n: [(Int, Int, Float)]) { let i = y * W + x; if d[i] > 0 { for (dx, dy, c) in n { let xx = x + dx, yy = y + dy; if xx >= 0, yy >= 0, xx < W, yy < H { d[i] = min(d[i], d[yy * W + xx] + c) } } } }
  for y in 0..<H { for x in 0..<W { relax(x, y, [(-1, 0, 1), (0, -1, 1), (-1, -1, 1.414), (1, -1, 1.414)]) } }
  for y in stride(from: H - 1, through: 0, by: -1) { for x in stride(from: W - 1, through: 0, by: -1) { relax(x, y, [(1, 0, 1), (0, 1, 1), (1, 1, 1.414), (-1, 1, 1.414)]) } }
  m = []
  // the outline of the area, half a brush inside its edge
  do { let r = widths[0] / 2 * S, inside = (0..<W * H).map { Double(d[$0]) >= r - 0.7 }
    var edge = (0..<W * H).map { i -> Bool in let x = i % W, y = i / W
      return inside[i] && (x == 0 || y == 0 || x == W - 1 || y == H - 1 || !inside[i - 1] || !inside[i + 1] || !inside[i - W] || !inside[i + W]) }
    let around = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
    func walk(_ from: Int) -> [Int] {
      var p = [from], dir = 0
      while true { let x = p.last! % W, y = p.last! / W; var to: (Int, Int)?
        for turn in [0, 1, -1, 2, -2, 3, -3, 4] { let q = (dir + turn + 8) % 8, xx = x + around[q].0, yy = y + around[q].1
          if xx >= 0, yy >= 0, xx < W, yy < H, edge[yy * W + xx] { to = (yy * W + xx, q); break } }
        guard let t = to else { return p }
        edge[t.0] = false; p.append(t.0); dir = t.1 }
    }
    for i in 0..<W * H where edge[i] {
      edge[i] = false
      let there = walk(i), back = walk(i), chain = back.dropFirst().reversed() + there
      if chain.count < 5 { continue }
      // average out the pixel steps, then keep a point every few pixels
      let pts = Array(chain).map { (Double($0 % W), Double($0 / W)) }
      var out: [(Double, Double)] = []
      for j in stride(from: 0, to: pts.count, by: 4) + [pts.count - 1] { let a = max(0, j - 2), z = min(pts.count - 1, j + 2), n = Double(z - a + 1)
        out.append((pts[a...z].reduce(0) { $0 + $1.0 } / n / S, pts[a...z].reduce(0) { $0 + $1.1 } / n / S)) }
      for part in stride(from: 0, to: out.count, by: 40) { let seg = Array(out[part..<min(out.count, part + 41)]); if seg.count > 1 || out.count == 1 { add(0, k, seg) } }
      let R = Int(r) + 1
      for (x, y) in pts { for yy in max(0, Int(y) - R)...min(H - 1, Int(y) + R) { for xx in max(0, Int(x) - R)...min(W - 1, Int(x) + R) where hypot(Double(xx) - x, Double(yy) - y) <= r - 0.3 { left[yy * W + xx] = false } } }
    }
  }
  for b in [3, 2, 1, 0] {
    let r = widths[b] / 2 * S, slack = b == 0 ? 0.7 : 0.4
    func runs(_ flip: Bool, _ left: inout [Bool]) -> [[(Double, Double)]] {
      var out: [[(Double, Double)]] = []; let A = flip ? W : H, B = flip ? H : W
      var u = Int(r * 0.6); let gap = max(2, Int(r * (b == 0 ? 1.75 : 1.65)))
      while u < A {
        var v = 0
        while v < B {
          func at(_ v: Int) -> Int { flip ? v * W + u : u * W + v }
          guard Double(d[at(v)]) >= r - slack else { v += 1; continue }
          var e = v; while e + 1 < B, Double(d[at(e + 1)]) >= r - slack { e += 1 }
          // only the part that still needs paint
          func needs(_ v: Int) -> Bool { let w = Int(r * 0.9); for o in stride(from: -w, through: w, by: max(1, w / 3)) { let uu = u + o; if uu >= 0, uu < A { let i = flip ? v * W + uu : uu * W + v; if left[i] { return true } } }; return false }
          var a = v
          while a <= e {
            while a <= e, !needs(a) { a += 1 }; if a > e { break }
            var z = a, last = a; while z <= e, z - last < Int(r * 5) + 8 { if needs(z) { last = z }; z += 1 }
            // skip specks
            if last - a >= (b == 0 ? 3 : 1) {
              let p0 = Double(a) / S, p1 = Double(last) / S, q = Double(u) / S
              out.append(last - a < 2 ? [flip ? (q, p0) : (p0, q)] : flip ? [(q, p0), (q, p1)] : [(p0, q), (p1, q)])
              let R = Int(r); for vv in max(0, a - R)...min(B - 1, last + R) { for uu in max(0, u - R)...min(A - 1, u + R) {
                let far = vv < a ? a - vv : vv > last ? vv - last : 0
                if Double(far * far + (uu - u) * (uu - u)) <= r * r + 1 { left[flip ? vv * W + uu : uu * W + vv] = false } } }
            }
            a = last + 1
          }
          v = e + 1
        }
        u += gap
      }
      return out
    }
    var l1 = left, l2 = left; let h = runs(false, &l1), v = runs(true, &l2)
    if h.count <= v.count { h.forEach { add(b, k, $0) }; left = l1 } else { v.forEach { add(b, k, $0) }; left = l2 }
  }
}
try! lines.joined(separator: "\n").write(toFile: args[3], atomically: true, encoding: .utf8)
try! NSBitmapImageRep(cgImage: sim.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[4]))
print("\(lines.count) strokes, \(keep.count) paints, size \(Wp) x \(Int(Hp))", (0...3).map { b in lines.filter { $0.hasPrefix("\(b) ") }.count })
