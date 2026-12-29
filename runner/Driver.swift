import XCTest

// One text command per connection. Listens on the phone's loopback only, the Mac reaches it over USB (usbmux).
final class Driver: XCTestCase {
  let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
  var issue: String?

  override func record(_ i: XCTIssue) { issue = i.compactDescription }

  // bundle id of the open app; SpringBoard keeps a full-screen "card:<bundle>:sceneID:..." for it. Home Screen: springboard.
  func front() -> String {
    let t = board.debugDescription
    guard let r = t.range(of: #"\{\{0\.0, 0\.0\}, [^\n]*'card:[^:']+:"#, options: .regularExpression),
          let c = t[r].range(of: "card:") else { return "com.apple.springboard" }
    return String(t[r][c.upperBound...].dropLast())
  }

  // Touches always go in as if the phone were upright, so points of an app lying on its side are turned first.
  func upright(_ strokes: [[Double]]) -> [[NSNumber]] {
    let side = XCUIDevice.shared.orientation
    guard side.isLandscape else { return strokes as [[NSNumber]] }
    let f = XCUIApplication(bundleIdentifier: front()).frame
    guard f.width > f.height else { return strokes as [[NSNumber]] } // an app that stays upright
    return strokes.map { s in
      s.indices.map { i in
        switch i % 3 {
        case 0: return (i + 1 < s.count ? (side == .landscapeLeft ? f.height - s[i + 1] : s[i + 1]) : s[i]) as NSNumber
        case 1: return (side == .landscapeLeft ? s[i - 1] : f.width - s[i - 1]) as NSNumber
        default: return s[i] as NSNumber
        }
      }
    }
  }

  func run(_ line: String) -> String {
    let p = line.split(separator: " ", maxSplits: 1).map(String.init)
    let cmd = p.first ?? "", rest = p.count > 1 ? p[1] : ""
    switch cmd {
    case "ping": // the Home Screen's own frame stays upright when the open app turns
      let f = (front() == "com.apple.springboard" ? board : XCUIApplication(bundleIdentifier: front())).frame
      return "\(f.width) \(f.height)"
    case "strokes": // x,y,seconds,x,y,seconds,... one stroke per word, they may overlap in time
      let strokes = rest.split(separator: " ").map { $0.split(separator: ",").compactMap { Double($0) } }
      return playStrokes(upright(strokes)) ?? "ok"
    case "front": return front()
    case "launch": XCUIApplication(bundleIdentifier: rest).activate()
    case "type": XCUIApplication(bundleIdentifier: front()).typeText(rest)
    case "key":
      let keys: [String: XCUIKeyboardKey] = ["return": .return, "delete": .delete, "tab": .tab, "space": .space, "escape": .escape]
      guard let k = keys[rest] else { return "keys: " + keys.keys.sorted().joined(separator: " ") }
      XCUIApplication(bundleIdentifier: front()).typeText(k.rawValue)
    case "volume": XCUIDevice.shared.press(rest == "up" ? .volumeUp : .volumeDown)
    case "turn": XCUIDevice.shared.orientation = ["left": .landscapeLeft, "right": .landscapeRight][rest] ?? .portrait
    case "close": XCUIApplication(bundleIdentifier: rest).terminate()
    case "open":
      guard let u = URL(string: rest) else { return "not a link" }
      XCUIDevice.shared.system.open(u)
    case "tree": return XCUIApplication(bundleIdentifier: rest.isEmpty ? front() : rest).debugDescription // no bundle: the open app
    default: return "unknown command"
    }
    return "ok"
  }

  func testDrive() {
    continueAfterFailure = true
    let s = socket(AF_INET, SOCK_STREAM, 0)
    var yes: Int32 = 1
    setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &yes, 4)
    var a = sockaddr_in()
    a.sin_family = sa_family_t(AF_INET)
    a.sin_port = UInt16(8123).bigEndian
    a.sin_addr.s_addr = inet_addr("127.0.0.1")
    let ok = withUnsafePointer(to: &a) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
    }
    precondition(ok == 0 && listen(s, 4) == 0, "bind failed")
    while true {
      let c = accept(s, nil, nil)
      if c < 0 { continue }
      setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &yes, 4)
      var buf = [UInt8](repeating: 0, count: 65536), got = [UInt8]()
      while got.last != 10, got.count < 8_000_000 { // a command ends with a newline
        let r = read(c, &buf, buf.count)
        if r <= 0 { break }
        got += buf[0..<r]
      }
      let line = String(decoding: got, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
      if line == "quit" { close(c); close(s); return }
      issue = nil
      var out = run(line)
      if let i = issue { out = "ERR " + i }
      let d = Array((out + "\n").utf8)
      var sent = 0
      while sent < d.count {
        let w = d[sent...].withUnsafeBytes { write(c, $0.baseAddress, $0.count) }
        if w <= 0 { break }
        sent += w
      }
      close(c)
    }
  }
}
