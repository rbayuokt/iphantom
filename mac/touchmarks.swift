// Draws the touches over the QuickTime view of the phone.
// Gets "<phone width> <phone height> <stroke> <stroke>..." from `iphantom` on UDP 8124. A stroke is x,y,seconds,x,y,seconds...
import AppKit

var phone = CGSize(width: 375, height: 812)
let lag = Double(ProcessInfo.processInfo.environment["MARK_LAG"] ?? "0.75")! // phone starts the touch about this much later

func quickTime() -> (id: Int, frame: CGRect)? {
  let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
  return all.filter { $0[kCGWindowOwnerName as String] as? String == "QuickTime Player" && $0[kCGWindowLayer as String] as? Int == 0 }
    .compactMap { w in
      guard let id = w[kCGWindowNumber as String] as? Int, let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b) else { return nil }
      return (id, r)
    }
    .first { abs($0.frame.width / $0.frame.height - phone.width / phone.height) < 0.05 }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let win = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
win.isOpaque = false; win.backgroundColor = .clear; win.ignoresMouseEvents = true; win.level = .normal
win.contentView!.wantsLayer = true
let pink = NSColor.systemPink.cgColor

func show(_ line: String) {
  let l = line.split(separator: " ")
  guard l.count > 2, let pw = Double(l[0]), let ph = Double(l[1]) else { return }
  phone = CGSize(width: pw, height: ph)
  guard let (qt, f) = quickTime(), let root = win.contentView?.layer else { return }
  win.setFrame(CGRect(x: f.minX, y: NSScreen.screens[0].frame.height - f.maxY, width: f.width, height: f.height), display: true)
  win.order(.above, relativeTo: qt) // sits on QuickTime, so windows that cover it cover the marks too
  let k = f.width / phone.width
  let start = CACurrentMediaTime() + lag

  func ripple(_ q: CGPoint, _ when: Double, _ dur: Double = 0.6) {
    let r = CAShapeLayer(), d = 44 * k
    r.path = CGPath(ellipseIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d), transform: nil)
    r.position = q; r.fillColor = pink.copy(alpha: 0.35); r.strokeColor = pink; r.lineWidth = 2; r.opacity = 0
    let s = CABasicAnimation(keyPath: "transform.scale"); s.fromValue = 0.4; s.toValue = 1.7
    let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = 1; o.toValue = 0
    let g = CAAnimationGroup(); g.animations = [s, o]; g.duration = dur; g.beginTime = when
    root.addSublayer(r); r.add(g, forKey: nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + when - CACurrentMediaTime() + dur) { r.removeFromSuperlayer() }
  }

  for word in l.dropFirst(2) {
    let n = word.split(separator: ",").compactMap { Double($0) }
    guard n.count >= 3 else { continue }
    let at = stride(from: 0, to: n.count - 2, by: 3).map { CGPoint(x: n[$0] * k, y: f.height - n[$0 + 1] * k) }
    let times = stride(from: 2, to: n.count, by: 3).map { n[$0] }, t0 = times[0], move = times.last! - t0, go = start + t0
    ripple(at[0], go, Set(at.map(\.x)).count == 1 && Set(at.map(\.y)).count == 1 ? max(0.6, move) : 0.6)
    guard let a = at.first, let b = at.last, at.contains(where: { hypot($0.x - a.x, $0.y - a.y) > 4 }) else { continue }
    let path = CGMutablePath(); path.addLines(between: at)
    let trail = CAShapeLayer(); trail.path = path; trail.strokeColor = pink.copy(alpha: 0.55); trail.fillColor = nil; trail.lineWidth = 7; trail.lineCap = .round; trail.opacity = 0
    let d = 26 * k, dot = CAShapeLayer(); dot.path = CGPath(ellipseIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d), transform: nil)
    dot.fillColor = pink; dot.strokeColor = .white; dot.lineWidth = 2; dot.position = b; dot.opacity = 0
    let end = move + 0.5, keys = times.map { NSNumber(value: ($0 - t0) / move) }
    func fade() -> CAKeyframeAnimation {
      let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [1, 1, 0]; o.keyTimes = [0, NSNumber(value: move / end), 1]; o.duration = end; o.beginTime = go; return o
    }
    let long = zip(at, at.dropFirst()).map { hypot($0.x - $1.x, $0.y - $1.y) }, total = long.reduce(0, +)
    var sum = 0.0
    let grow = CAKeyframeAnimation(keyPath: "strokeEnd"); grow.values = [0] + long.map { sum += $0; return sum / total }; grow.keyTimes = keys; grow.duration = move; grow.beginTime = go
    let run = CAKeyframeAnimation(keyPath: "position"); run.values = at.map { NSValue(point: $0) }; run.keyTimes = keys; run.duration = move; run.beginTime = go
    root.addSublayer(trail); root.addSublayer(dot)
    trail.add(fade(), forKey: "o"); trail.add(grow, forKey: "g"); dot.add(fade(), forKey: "o"); dot.add(run, forKey: "r")
    ripple(b, go + move)
    DispatchQueue.main.asyncAfter(deadline: .now() + go - CACurrentMediaTime() + end) { trail.removeFromSuperlayer(); dot.removeFromSuperlayer() }
  }
}

let s = socket(AF_INET, SOCK_DGRAM, 0)
var addr = sockaddr_in(); addr.sin_family = sa_family_t(AF_INET); addr.sin_port = UInt16(8124).bigEndian; addr.sin_addr.s_addr = inet_addr("127.0.0.1")
let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
guard bound == 0 else { fatalError("port 8124 is busy") }
DispatchQueue.global().async {
  var buf = [UInt8](repeating: 0, count: 9216)
  while true {
    let r = recv(s, &buf, buf.count, 0)
    if r > 0 { let l = String(decoding: buf[0..<r], as: UTF8.self); DispatchQueue.main.async { show(l) } }
  }
}
app.run()
