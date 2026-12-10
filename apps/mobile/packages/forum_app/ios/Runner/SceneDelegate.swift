import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var reservedRegionsBridge: YourTJReservedRegionsBridge?
  private var opticalEnvironmentBridge: YourTJOpticalEnvironmentBridge?

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for context in connectionOptions.urlContexts {
      (UIApplication.shared.delegate as? AppDelegate)?.accountReturnBridge.handle(context.url)
    }
    if let controller = window?.rootViewController as? FlutterViewController {
      reservedRegionsBridge = YourTJReservedRegionsBridge(controller: controller)
      opticalEnvironmentBridge = YourTJOpticalEnvironmentBridge(controller: controller)
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    let bridge = (UIApplication.shared.delegate as? AppDelegate)?.accountReturnBridge
    let other = Set(URLContexts.filter { bridge?.handle($0.url) != true })
    if !other.isEmpty { super.scene(scene, openURLContexts: other) }
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    reservedRegionsBridge?.dispose()
    reservedRegionsBridge = nil
    opticalEnvironmentBridge?.dispose()
    opticalEnvironmentBridge = nil
    super.sceneDidDisconnect(scene)
  }
}

// Uses active occlusion and division regions in this view's coordinates, as described by
// https://developer.apple.com/videos/play/tech-talks/111463/
private final class YourTJReservedRegionsBridge: NSObject, FlutterStreamHandler {
  private weak var view: UIView?
  private let channel: FlutterEventChannel
  private var stopUpdates: (() -> Void)?
  private var sink: FlutterEventSink?
  private var previous: NSDictionary?

  init(controller: FlutterViewController) {
    view = controller.view
    channel = FlutterEventChannel(
      name: "yourtj/window_reserved_regions",
      binaryMessenger: controller.binaryMessenger
    )
    super.init()
    channel.setStreamHandler(self)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stopUpdates?()
    stopUpdates = nil
    sink = events
    previous = nil
    guard let view else { return nil }
    // Passive observation: do not request display frames just to poll geometry.
    // Region changes can occur without a window-size change (system chrome),
    // and verticalBarEdge/sizeClass updates can arrive via trait changes.
    #if compiler(>=6.4)
      if #available(iOS 27.1, *) {
        MainActor.assumeIsolated {
          let link = UIUpdateLink(view: view) { [weak self] _, _ in self?.publish() }
          link.requiresContinuousUpdates = false
          link.isEnabled = true
          let observedTraits: [UITrait] =
            UITraitCollection.systemTraitsAffectingVerticalBarEdge + [
              UITraitHorizontalSizeClass.self,
              UITraitVerticalSizeClass.self,
              UITraitUserInterfaceIdiom.self,
            ]
          let traitRegistration = view.registerForTraitChanges(observedTraits) {
            [weak self] (_: UIView, _: UITraitCollection) in
            self?.publish()
          }
          stopUpdates = { [weak view] in
            MainActor.assumeIsolated {
              link.isEnabled = false
              view?.unregisterForTraitChanges(traitRegistration)
            }
          }
          publish()
        }
        return nil
      }
    #endif
    // An older SDK/OS has no authoritative outside-safe-area geometry.
    events(nil)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stopUpdates?()
    stopUpdates = nil
    sink = nil
    previous = nil
    return nil
  }

  func dispose() {
    _ = onCancel(withArguments: nil)
    channel.setStreamHandler(nil)
  }

  #if compiler(>=6.4)
  @MainActor
  @available(iOS 27.1, *)
  private func publish() {
    guard let view, let window = view.window, let scene = window.windowScene, let sink else { return }
    let bounds = view.bounds
    var occlusionFrames = view.reservedRegions(kind: .occlusion)
      .filter { $0.isActive }.map(\.frame)
    if let statusBar = scene.statusBarManager, !statusBar.isStatusBarHidden {
      occlusionFrames.append(scene.coordinateSpace.convert(statusBar.statusBarFrame, to: view))
    }
    let divisionFrames = view.reservedRegions(kind: .division)
      .filter { $0.isActive }.map(\.frame)
    let occlusions = Self.visibleRectArrays(from: occlusionFrames, in: bounds)
    let divisionRects = Self.visibleRectArrays(from: divisionFrames, in: bounds)
    let safe = view.safeAreaInsets
    let traits = view.traitCollection
    let message: NSDictionary = [
      "width": Double(bounds.width),
      "height": Double(bounds.height),
      "safeArea": [Double(safe.left), Double(safe.top), Double(safe.right), Double(safe.bottom)],
      "occlusions": occlusions,
      "divisionRects": divisionRects,
      "verticalBarEdge": Self.verticalBarEdgeName(traits.verticalBarEdge),
      "horizontalSizeClass": Self.sizeClassName(traits.horizontalSizeClass),
      "verticalSizeClass": Self.sizeClassName(traits.verticalSizeClass),
      "userInterfaceIdiom": Self.idiomName(traits.userInterfaceIdiom),
    ]
    guard previous != message else { return }
    previous = message
    sink(message)
  }

  private static func visibleRectArrays(from frames: [CGRect], in bounds: CGRect) -> [[Double]] {
    frames.compactMap { frame -> [Double]? in
      let visible = frame.intersection(bounds)
      guard !visible.isNull, !visible.isEmpty else { return nil }
      return [
        Double(visible.minX - bounds.minX),
        Double(visible.minY - bounds.minY),
        Double(visible.width),
        Double(visible.height),
      ]
    }
  }

  @available(iOS 27.1, *)
  private static func verticalBarEdgeName(_ edge: UIVerticalBarEdge) -> String {
    switch edge {
    case .leading: return "leading"
    case .trailing: return "trailing"
    case .unspecified: return "unspecified"
    @unknown default: return "unspecified"
    }
  }

  private static func sizeClassName(_ sizeClass: UIUserInterfaceSizeClass) -> String {
    switch sizeClass {
    case .compact: return "compact"
    case .regular: return "regular"
    case .unspecified: return "unspecified"
    @unknown default: return "unspecified"
    }
  }

  private static func idiomName(_ idiom: UIUserInterfaceIdiom) -> String {
    switch idiom {
    case .phone: return "phone"
    case .pad: return "pad"
    default: return "unspecified"
    }
  }
  #endif
}

// Publishes accessibility, power, thermal and OS-version signals on iOS 15.0+
// via passive NotificationCenter observers so Liquid Glass degrades smoothly.
private final class YourTJOpticalEnvironmentBridge: NSObject, FlutterStreamHandler {
  private let channel: FlutterEventChannel
  private var observers: [NSObjectProtocol] = []
  private var sink: FlutterEventSink?
  private var previous: NSDictionary?

  init(controller: FlutterViewController) {
    channel = FlutterEventChannel(
      name: "yourtj/optical_environment",
      binaryMessenger: controller.binaryMessenger
    )
    super.init()
    channel.setStreamHandler(self)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    removeObservers()
    sink = events
    previous = nil
    let center = NotificationCenter.default
    let notifications: [Notification.Name] = [
      UIAccessibility.reduceTransparencyStatusDidChangeNotification,
      UIAccessibility.reduceMotionStatusDidChangeNotification,
      UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
      Notification.Name.NSProcessInfoPowerStateDidChange,
      ProcessInfo.thermalStateDidChangeNotification,
      UIApplication.didBecomeActiveNotification,
    ]
    observers = notifications.map { name in
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        self?.publish()
      }
    }
    publish()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    removeObservers()
    sink = nil
    previous = nil
    return nil
  }

  func dispose() {
    _ = onCancel(withArguments: nil)
    channel.setStreamHandler(nil)
  }

  private func removeObservers() {
    let center = NotificationCenter.default
    for token in observers {
      center.removeObserver(token)
    }
    observers.removeAll()
  }

  private func publish() {
    guard let sink else { return }
    let processInfo = ProcessInfo.processInfo
    let message: NSDictionary = [
      "reduceTransparency": UIAccessibility.isReduceTransparencyEnabled,
      "reduceMotion": UIAccessibility.isReduceMotionEnabled,
      "increaseContrast": UIAccessibility.isDarkerSystemColorsEnabled,
      "lowPowerMode": processInfo.isLowPowerModeEnabled,
      "thermalState": Self.thermalStateName(processInfo.thermalState),
      "iosMajorVersion": Int(processInfo.operatingSystemVersion.majorVersion),
    ]
    guard previous != message else { return }
    previous = message
    sink(message)
  }

  private static func thermalStateName(_ state: ProcessInfo.ThermalState) -> String {
    switch state {
    case .nominal: return "nominal"
    case .fair: return "fair"
    case .serious: return "serious"
    case .critical: return "critical"
    @unknown default: return "nominal"
    }
  }
}
