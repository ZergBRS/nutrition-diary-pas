import Flutter
import UIKit
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    WorkmanagerPlugin.registerBGProcessingTask(withIdentifier: "ru.lgtu.diary.sync")
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DiaryGlass")
    registrar?.register(DiaryGlassFactory(), withId: "diary/glass")
  }
}

// UIKit supplies only the material. The Flutter controls above it retain focus,
// accessibility labels and the same navigation state on both platforms.
private final class DiaryGlassFactory: NSObject, FlutterPlatformViewFactory {
  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    DiaryGlass(frame: frame)
  }
}

private final class DiaryGlass: NSObject, FlutterPlatformView {
  private let glass = UIVisualEffectView()

  init(frame: CGRect) {
    super.init()
    glass.frame = frame
    glass.isUserInteractionEnabled = false
    glass.accessibilityElementsHidden = true
    glass.clipsToBounds = true
    glass.layer.cornerRadius = 34
    #if compiler(>=6.2)
    if #available(iOS 26.0, *) {
      glass.cornerConfiguration = .capsule()
    }
    #endif
    updateMaterial()
    NotificationCenter.default.addObserver(
      self, selector: #selector(updateMaterial),
      name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil
    )
  }

  @objc private func updateMaterial() {
    if UIAccessibility.isReduceTransparencyEnabled {
      glass.effect = nil
      glass.backgroundColor = .secondarySystemBackground
      return
    }
    glass.backgroundColor = .clear
    #if compiler(>=6.2)
    if #available(iOS 26.0, *) {
      glass.effect = UIGlassEffect(style: .regular)
      return
    }
    #endif
    glass.effect = UIBlurEffect(style: .systemMaterial)
  }

  func view() -> UIView { glass }
}
