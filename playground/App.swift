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
}

final class TouchWindow: UIWindow {
  private var start = CGPoint.zero, t0 = 0.0, prev = CGPoint.zero

  override func sendEvent(_ e: UIEvent) {
    super.sendEvent(e)
    for t in e.allTouches ?? [] {
      let p = t.location(in: self)
      switch t.phase {
      case .began: start = p; prev = p; t0 = t.timestamp; mark(p, 56)
      case .moved: if hypot(p.x - prev.x, p.y - prev.y) > 4 { mark(p, 20); prev = p }
      case .ended, .cancelled:
        mark(p, 56)
        let dx = p.x - start.x, dy = p.y - start.y
        let kind = hypot(dx, dy) < 10 ? "tap" : abs(dx) > abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up")
        Log.shared.last = String(format: "%@ from %.0f,%.0f to %.0f,%.0f in %.2fs", kind, start.x, start.y, p.x, p.y, t.timestamp - t0)
      default: break
      }
    }
  }

  private func mark(_ p: CGPoint, _ d: CGFloat) {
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
      .frame(height: 220).accessibilityIdentifier("list")
      HStack {
        Text("Tap: \(log.taps)").frame(width: 150, height: 44).background(.yellow.opacity(0.4))
          .onTapGesture { log.taps += 1 }.accessibilityIdentifier("tap-box")
        Text("Hold: \(log.holds)").frame(width: 150, height: 44).background(.green.opacity(0.3))
          .onLongPressGesture { log.holds += 1 }.accessibilityIdentifier("hold-box")
      }
      TextField("Type here", text: $log.text).textFieldStyle(.roundedBorder).autocorrectionDisabled().accessibilityIdentifier("field")
      Spacer(minLength: 0)
    }
    .padding(16).ignoresSafeArea(.keyboard)
  }
}
