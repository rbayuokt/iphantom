import XCTest

// One text command per connection. Listens on the phone's loopback only, the Mac reaches it over USB (usbmux).
final class Driver: XCTestCase {
  let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
  var issue: String?

  override func record(_ i: XCTIssue) { issue = i.compactDescription }

  func at(_ x: Double, _ y: Double) -> XCUICoordinate {
    board.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
  }

  // bundle id of the open app; SpringBoard keeps a full-screen "card:<bundle>:sceneID:..." for it. Home Screen: springboard.
  func front() -> String {
    let t = board.debugDescription
    guard let r = t.range(of: #"\{\{0\.0, 0\.0\}, [^\n]*'card:[^:']+:"#, options: .regularExpression),
          let c = t[r].range(of: "card:") else { return "com.apple.springboard" }
    return String(t[r][c.upperBound...].dropLast())
  }

  func run(_ line: String) -> String {
    let p = line.split(separator: " ", maxSplits: 1).map(String.init)
    let cmd = p.first ?? "", rest = p.count > 1 ? p[1] : ""
    let n = rest.split(separator: " ").compactMap { Double($0) }
    switch (cmd, n.count) {
    case ("ping", _): return "\(board.frame.width) \(board.frame.height)"
    case ("tap", 2): at(n[0], n[1]).tap()
    case ("dtap", 2): at(n[0], n[1]).doubleTap()
    case ("press", 3): at(n[0], n[1]).press(forDuration: n[2])
    case ("drag", 6...7): // x1 y1 x2 y2 hold-before velocity(pt/s) [hold-after]
      at(n[0], n[1]).press(forDuration: n[4], thenDragTo: at(n[2], n[3]),
                           withVelocity: XCUIGestureVelocity(n[5]), thenHoldForDuration: n.count > 6 ? n[6] : 0)
    case ("front", _): return front()
    case ("launch", _): XCUIApplication(bundleIdentifier: rest).activate()
    case ("type", _): XCUIApplication(bundleIdentifier: front()).typeText(rest)
    case ("tree", _): return XCUIApplication(bundleIdentifier: rest.isEmpty ? front() : rest).debugDescription // no bundle: the open app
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
      var buf = [UInt8](repeating: 0, count: 4096)
      let r = read(c, &buf, buf.count)
      let line = r > 0 ? String(decoding: buf[0..<r], as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) : ""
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
