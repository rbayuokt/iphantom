import SwiftUI
import UIKit

// Gesture test app: every control shows its value, every touch is drawn and logged.
final class Log: ObservableObject {
  static let shared = Log()
  @Published var last = "none"
  @Published var slider = 50.0
  @Published var bar = 50.0
  @Published var page = 0
  @Published var listTop = 0
  @Published var taps = 0
  @Published var holds = 0
  @Published var text = ""
  @Published var zoom = 1.0
  @Published var angle = 0.0
  @Published var drawing = false
}

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
  func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
    let c = UISceneConfiguration(name: nil, sessionRole: s.role)
    c.delegateClass = SceneDelegate.self
    return c
  }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  func scene(_ s: UIScene, willConnectTo: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let s = s as? UIWindowScene else { return }
    let w = TouchWindow(windowScene: s)
    w.rootViewController = UIHostingController(rootView: Playground())
    w.makeKeyAndVisible()
    window = w
  }
  func scene(_ s: UIScene, openURLContexts c: Set<UIOpenURLContext>) { Log.shared.last = "link \(c.first?.url.absoluteString ?? "")" }
}

final class TouchWindow: UIWindow {
  private var start = CGPoint.zero, t0 = 0.0, prev = CGPoint.zero, fingers = 0

  override func sendEvent(_ e: UIEvent) {
    super.sendEvent(e)
    let down = (e.allTouches ?? []).filter { $0.phase != .ended && $0.phase != .cancelled }.count
    fingers = max(fingers, down)
    for t in e.allTouches ?? [] {
      let p = t.location(in: self)
      switch t.phase {
      case .began: start = p; prev = p; t0 = t.timestamp; mark(p, 56)
      case .moved: if hypot(p.x - prev.x, p.y - prev.y) > 4 { mark(p, 20); prev = p }
      case .ended, .cancelled:
        mark(p, 56)
        let dx = p.x - start.x, dy = p.y - start.y
        let kind = hypot(dx, dy) < 10 ? "tap" : abs(dx) > abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up")
        Log.shared.last = String(format: "%d finger %@ from %.0f,%.0f to %.0f,%.0f in %.2fs", fingers, kind, start.x, start.y, p.x, p.y, t.timestamp - t0)
      default: break
      }
    }
    if down == 0 { fingers = 0 }
  }

  private func mark(_ p: CGPoint, _ d: CGFloat) {
    if Log.shared.drawing { return }
    let v = UIView(frame: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
    v.backgroundColor = UIColor.systemPink.withAlphaComponent(0.45)
    v.layer.cornerRadius = d / 2
    v.isUserInteractionEnabled = false
    addSubview(v)
    UIView.animate(withDuration: 0.8, animations: { v.alpha = 0; v.transform = .init(scaleX: 1.6, y: 1.6) }) { _ in v.removeFromSuperview() }
  }
}

struct Playground: View {
  @ObservedObject var log = Log.shared

  func value(_ id: String, _ s: String) -> some View {
    Text(s).font(.footnote.monospaced()).lineLimit(1).minimumScaleFactor(0.5).accessibilityIdentifier(id)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      value("last", "last: \(log.last)")
      value("slider-value", String(format: "slider: %.1f%%", log.slider))
      Slider(value: $log.slider, in: 0...100).accessibilityIdentifier("slider")
      value("bar-value", String(format: "bar: %.1f%%", log.bar))
      GeometryReader { g in
        ZStack(alignment: .leading) {
          Capsule().fill(.gray.opacity(0.3))
          Capsule().fill(.blue).frame(width: g.size.width * log.bar / 100)
        }
        .frame(height: 8).frame(maxHeight: .infinity).contentShape(Rectangle())
        // like a video bar: follows the finger, needs 6 pt before it starts
        .gesture(DragGesture(minimumDistance: 6).onChanged { log.bar = min(100, max(0, $0.location.x / g.size.width * 100)) })
      }
      .frame(height: 28).accessibilityElement().accessibilityIdentifier("bar")
      value("page-value", "page: \(log.page)")
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(spacing: 0) {
          ForEach(0..<5) { i in
            Text("Page \(i)").font(.title).frame(maxHeight: .infinity).containerRelativeFrame(.horizontal)
              .background(Color(hue: Double(i) / 5, saturation: 0.35, brightness: 1))
          }
        }.scrollTargetLayout()
      }
      .scrollTargetBehavior(.paging)
      .onScrollGeometryChange(for: Int.self) { Int(($0.contentOffset.x / max(1, $0.containerSize.width)).rounded()) } action: { _, p in log.page = p }
      .frame(height: 110)
      value("list-value", "list top: \(log.listTop) pt")
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(0..<200) { i in
            Text("Row \(i)").frame(maxWidth: .infinity, minHeight: 40).background(i % 2 == 0 ? Color.gray.opacity(0.12) : .clear)
          }
        }
      }
      .onScrollGeometryChange(for: Int.self) { Int($0.contentOffset.y) } action: { _, y in log.listTop = y }
      .frame(height: 190).accessibilityIdentifier("list")
      HStack {
        Text("Tap: \(log.taps)").frame(width: 105, height: 44).background(.yellow.opacity(0.4))
          .onTapGesture { log.taps += 1 }.accessibilityIdentifier("tap-box")
        Text("Hold: \(log.holds)").frame(width: 105, height: 44).background(.green.opacity(0.3))
          .onLongPressGesture { log.holds += 1 }.accessibilityIdentifier("hold-box")
        Text("Draw").frame(width: 105, height: 44).background(.blue.opacity(0.4))
          .onTapGesture { log.drawing = true }.accessibilityIdentifier("draw")
      }
      TextField("Type here", text: $log.text).textFieldStyle(.roundedBorder).autocorrectionDisabled().accessibilityIdentifier("field")
      ZStack {
        Rectangle().fill(.purple.opacity(0.25))
        Text(String(format: "zoom: %.2fx", log.zoom)).accessibilityIdentifier("zoom-value").offset(y: -10)
        Text(String(format: "angle: %.0f°", log.angle)).accessibilityIdentifier("angle-value").offset(y: 10)
      }
      .font(.footnote.monospaced()).frame(height: 72)
      .overlay { TwoFingers().accessibilityIdentifier("zoom-box") }
      Spacer(minLength: 0)
    }
    .padding(16).ignoresSafeArea(.keyboard)
    .fullScreenCover(isPresented: $log.drawing) { Canvas().ignoresSafeArea().statusBarHidden() }
  }
}

/// Shows the last pinch and the last turn. UIKit, because SwiftUI's pair of these stops after the first gesture.
struct TwoFingers: UIViewRepresentable {
  final class Box: UIView, UIGestureRecognizerDelegate {
    @objc func pinch(_ g: UIPinchGestureRecognizer) { if g.numberOfTouches == 2 { Log.shared.zoom = g.scale } }
    @objc func turn(_ g: UIRotationGestureRecognizer) { if g.numberOfTouches == 2 { Log.shared.angle = g.rotation * 180 / .pi } }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }
  }
  func makeUIView(context: Context) -> Box {
    let v = Box()
    v.isMultipleTouchEnabled = true
    v.isAccessibilityElement = true
    for g in [UIPinchGestureRecognizer(target: v, action: #selector(Box.pinch)), UIRotationGestureRecognizer(target: v, action: #selector(Box.turn))] {
      g.delegate = v
      v.addGestureRecognizer(g)
    }
    return v
  }
  func updateUIView(_ v: Box, context: Context) {}
}

struct Canvas: UIViewRepresentable {
  func makeUIView(context: Context) -> CanvasView { CanvasView() }
  func updateUIView(_ v: CanvasView, context: Context) {}
}

/// Paper with a palette under it: 120 paints (a column per hue, dark to light) 4 brushes, and a soft
/// switch that makes the brush twice as wide, blurred at the edge and see-through, so paints mix. Every finger draws.
final class CanvasView: UIView {
  static let hues: [(CGFloat, CGFloat)] = [(0, 0), (0.01, 0.75), (0.04, 0.7), (0.06, 0.5), (0.08, 0.7), (0.09, 0.4), (0.11, 0.6), (0.12, 0.3), (0.15, 0.55), (0.2, 0.35), (0.35, 0.25), (0.52, 0.25), (0.57, 0.6), (0.58, 0.35), (0.09, 0.85)]
  static let paints: [UIColor] = (0..<8).flatMap { shade in
    hues.map { UIColor(hue: $0.0, saturation: $0.1, brightness: CGFloat(shade) / 7 * 0.94 + 0.06, alpha: 1) }
  }
  static let brushes: [CGFloat] = [1.5, 3, 7, 16]
  static let bar: CGFloat = 200

  private var paint = 0, brush = 1, soft = false, ink: CGContext?
  private var lines: [UITouch: [CGPoint]] = [:], rings: [UITouch: CALayer] = [:]

  override init(frame: CGRect) {
    super.init(frame: frame)
    isMultipleTouchEnabled = true
    backgroundColor = .white
    isAccessibilityElement = true
    accessibilityIdentifier = "canvas"
  }
  required init?(coder: NSCoder) { fatalError() }

  var paper: CGRect { CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - Self.bar) }

  func swatch(_ i: Int) -> CGRect {
    let n = Self.hues.count, w = bounds.width / CGFloat(n)
    return CGRect(x: CGFloat(i % n) * w, y: paper.maxY + CGFloat(i / n) * 16, width: w, height: 16)
  }
  func brushBox(_ i: Int) -> CGRect { CGRect(x: CGFloat(i) * bounds.width / 5, y: paper.maxY + 130, width: bounds.width / 5, height: 36) }

  override func layoutSubviews() {
    guard ink == nil, bounds.width > 0 else { return }
    let s = window?.screen.scale ?? 3
    ink = CGContext(data: nil, width: Int(paper.width * s), height: Int(paper.height * s), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)
    ink?.setFillColor(UIColor.white.cgColor)
    ink?.fill(CGRect(x: 0, y: 0, width: 9999, height: 9999))
    ink?.translateBy(x: 0, y: paper.height * s)
    ink?.scaleBy(x: s, y: -s)
    ink?.setLineCap(.round)
    ink?.setLineJoin(.round)
  }

  override func draw(_ r: CGRect) {
    guard let g = UIGraphicsGetCurrentContext() else { return }
    if r.intersects(paper), let i = ink?.makeImage() { UIImage(cgImage: i).draw(in: paper) }
    guard r.maxY > paper.maxY else { return }
    for (i, c) in Self.paints.enumerated() {
      c.setFill(); g.fill(swatch(i))
      if i == paint { UIColor.systemPink.setStroke(); g.stroke(swatch(i).insetBy(dx: 2, dy: 2), width: 3) }
    }
    for (i, b) in Self.brushes.enumerated() {
      let q = brushBox(i)
      (i == brush ? UIColor.systemPink : .darkGray).setFill()
      g.fillEllipse(in: CGRect(x: q.midX - b / 2, y: q.midY - b / 2, width: b, height: b))
    }
    ("soft" as NSString).draw(at: CGPoint(x: brushBox(4).midX - 14, y: brushBox(4).midY - 9),
                              withAttributes: [.font: UIFont.boldSystemFont(ofSize: 15), .foregroundColor: soft ? UIColor.systemPink : .darkGray])
  }

  override func touchesBegan(_ ts: Set<UITouch>, with e: UIEvent?) {
    for t in ts {
      let p = t.location(in: self)
      ring(t, p)
      if paper.contains(p) { lines[t] = [p]; if !soft { line([p, p]) }; continue }
      if let i = Self.paints.indices.first(where: { swatch($0).contains(p) }) { paint = i }
      if let i = Self.brushes.indices.first(where: { brushBox($0).contains(p) }) { brush = i }
      if brushBox(4).contains(p) { soft.toggle() }
      accessibilityValue = "paint \(paint) brush \(brush) \(soft ? "soft" : "solid")"
      setNeedsDisplay(CGRect(x: 0, y: paper.maxY, width: bounds.width, height: Self.bar))
    }
  }

  override func touchesMoved(_ ts: Set<UITouch>, with e: UIEvent?) {
    CATransaction.begin(); CATransaction.setDisableActions(true)
    for t in ts {
      rings[t]?.position = t.location(in: self)
      guard let from = lines[t]?.last else { continue }
      let new = (e?.coalescedTouches(for: t) ?? [t]).map { $0.location(in: self) }.filter(paper.contains)
      lines[t]! += new
      if !soft { line([from] + new) }
    }
    CATransaction.commit()
  }

  override func touchesEnded(_ ts: Set<UITouch>, with e: UIEvent?) {
    for t in ts {
      if let l = lines.removeValue(forKey: t), soft { line(l) } // see-through paint goes on in one go, or its joints would show
      guard let r = rings.removeValue(forKey: t) else { continue }
      CATransaction.begin(); CATransaction.setAnimationDuration(0.25); CATransaction.setCompletionBlock { r.removeFromSuperlayer() }
      r.opacity = 0
      CATransaction.commit()
    }
  }
  override func touchesCancelled(_ ts: Set<UITouch>, with e: UIEvent?) { touchesEnded(ts, with: e) }

  /// Shows where a finger is. Lives over the paper, never in the drawing.
  private func ring(_ t: UITouch, _ p: CGPoint) {
    let r = CALayer()
    r.bounds = CGRect(x: 0, y: 0, width: 30, height: 30)
    r.position = p
    r.cornerRadius = 15
    r.borderWidth = 2.5
    r.borderColor = UIColor.systemPink.cgColor
    r.backgroundColor = UIColor.systemPink.withAlphaComponent(0.25).cgColor
    layer.addSublayer(r)
    rings[t] = r
  }

  private func line(_ p: [CGPoint]) {
    guard let ink, let first = p.first else { return }
    let w = Self.brushes[brush] * (soft ? 2 : 1), path = CGMutablePath()
    path.move(to: first)
    p.dropFirst().forEach { path.addLine(to: $0) }
    if p.count == 1 { path.addLine(to: first) }
    // soft: five strokes inside each other, thin on their own
    for k in soft ? [1, 0.8, 0.6, 0.4, 0.2] : [1] as [CGFloat] {
      ink.setStrokeColor(Self.paints[paint].withAlphaComponent(soft ? 0.13 : 1).cgColor)
      ink.setLineWidth(w * k)
      ink.addPath(path)
      ink.strokePath()
    }
    setNeedsDisplay(path.boundingBoxOfPath.insetBy(dx: -w, dy: -w))
  }
}
