import Flutter
import CoreLocation
import UIKit
// Для кнопок в уведомлениях: фоновый движок получает плагины через этот вызов.
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var compassCapabilityChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    }

    WatchSyncManager.shared.activate()
    BackgroundCityMonitor.shared.restore()

    if let url = launchOptions?[.url] as? URL, url.scheme == "dauam" {
      LiveActivityManager.handleDeepLink(url.absoluteString)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationWillTerminate(_ application: UIApplication) {
    LiveActivityManager.stopAllActivities()
    super.applicationWillTerminate(application)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    LiveActivityManager.cleanupExpiredPrayerActivities()
    WatchSyncManager.shared.refreshFromSharedStore()
    super.applicationDidBecomeActive(application)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.scheme == "dauam" {
      LiveActivityManager.handleDeepLink(url.absoluteString)
    }
    return super.application(app, open: url, options: options) || url.scheme == "dauam"
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    // Кнопки «Выполнено» / «Через 10 мин» работают без открытия приложения:
    // их обрабатывает отдельный фоновый движок, которому нужны плагины.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    let registry = engineBridge.pluginRegistry
    GeneratedPluginRegistrant.register(with: registry)

    if let registrar = registry.registrar(forPlugin: "LiveActivityManager") {
      LiveActivityManager.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "WidgetDataManager") {
      WidgetDataManager.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "BackgroundCityMonitor") {
      BackgroundCityMonitor.shared.register(messenger: registrar.messenger())
    }
    if let registrar = registry.registrar(forPlugin: "AlarmManager") {
      AlarmManager.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "ZikrSpeechManager") {
      ZikrSpeechManager.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "CompassCapability") {
      let channel = FlutterMethodChannel(
        name: "kz.dauam/compass_capability",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        guard call.method == "isCompassAvailable" else {
          result(FlutterMethodNotImplemented)
          return
        }
        result(CLLocationManager.headingAvailable())
      }
      compassCapabilityChannel = channel
    }
  }
}
