import CoreLocation
import Flutter
import UIKit

/// Core Location can wake the native process without a Flutter screen.
final class BackgroundCityMonitor: NSObject, CLLocationManagerDelegate {
  static let shared = BackgroundCityMonitor()
  private let defaults = UserDefaults.standard
  private let consentKey = "dauam.backgroundCityEnabled"
  private let updatedCityKey = "dauam.backgroundCityCommitted"
  private let manager = CLLocationManager()
  private let foregroundFix = CLLocationManager()
  private var channel: FlutterMethodChannel?
  private var monitoring = false
  private var awaitingInitialPermission = false
  private var lookup: Task<Void, Never>?
  private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
  private lazy var cities: [BackgroundPrayerCity] = {
    let path = "Frameworks/App.framework/flutter_assets/assets/data/cities.json"
    let data = try? Data(contentsOf: Bundle.main.bundleURL.appendingPathComponent(path))
    return data.flatMap { try? JSONDecoder().decode([BackgroundPrayerCity].self, from: $0) } ?? []
  }()

  private var enabled: Bool { defaults.bool(forKey: consentKey) }
  private var authorized: Bool { manager.authorizationStatus == .authorizedAlways }
  var hasAutomaticCity: Bool { defaults.bool(forKey: updatedCityKey) }

  func restore() {
    manager.delegate = self
    foregroundFix.delegate = self
    foregroundFix.desiredAccuracy = kCLLocationAccuracyKilometer
    reconcileMonitoring()
  }

  func refreshOnForeground() {
    // Permission is rechecked when returning from Settings.
    if !reconcileMonitoring() && monitoring { foregroundFix.requestLocation() }
  }

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kz.dauam/background_city", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self else { reply(FlutterMethodNotImplemented); return }
      switch call.method {
      case "status":
        self.reconcileMonitoring()
        reply(self.status)
      case "setEnabled":
        guard let enabled = call.arguments as? Bool else { reply(FlutterMethodNotImplemented); return }
        self.setEnabled(enabled)
        reply(self.status)
      case "openSettings":
        if let url = URL(string: UIApplication.openSettingsURLString) {
          UIApplication.shared.open(url)
        }
        reply(nil)
      default: reply(FlutterMethodNotImplemented)
      }
    }
  }

  private var status: [String: Bool] {
    ["enabled": enabled, "authorized": authorized, "available": CLLocationManager.significantLocationChangeMonitoringAvailable()]
  }

  private func setEnabled(_ enabled: Bool) {
    defaults.set(enabled, forKey: consentKey)
    if !enabled { defaults.removeObject(forKey: updatedCityKey) }
    awaitingInitialPermission = false
    if enabled {
      switch manager.authorizationStatus {
      case .notDetermined:
        awaitingInitialPermission = true
        manager.requestWhenInUseAuthorization()
      case .authorizedWhenInUse:
        manager.requestAlwaysAuthorization()
      default: break
      }
    }
    reconcileMonitoring()
  }

  @discardableResult
  private func reconcileMonitoring() -> Bool {
    let shouldMonitor = enabled && authorized && CLLocationManager.significantLocationChangeMonitoringAvailable()
    if shouldMonitor && !monitoring {
      monitoring = true
      manager.startMonitoringSignificantLocationChanges()
      if UIApplication.shared.applicationState == .active { foregroundFix.requestLocation() }
      return true
    } else if !shouldMonitor && monitoring {
      monitoring = false
      manager.stopMonitoringSignificantLocationChanges()
      lookup?.cancel()
      finishBackgroundTask()
    }
    return false
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard manager === self.manager else { return }
    if enabled && awaitingInitialPermission && manager.authorizationStatus == .authorizedWhenInUse {
      awaitingInitialPermission = false
      manager.requestAlwaysAuthorization()
    }
    reconcileMonitoring()
    channel?.invokeMethod("statusChanged", arguments: nil)
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // Keep the last known schedule until the next fresh location event.
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard enabled, authorized, let location = locations.last,
      location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 10_000,
      abs(location.timestamp.timeIntervalSinceNow) <= 120,
      CLLocationCoordinate2DIsValid(location.coordinate) else { return }
    let coordinate = location.coordinate
    let current = BackgroundPrayerCity.selected(in: defaults)
    let currentDistance = current.distance(toLat: coordinate.latitude, lng: coordinate.longitude)
    if currentDistance * 1000 <= max(location.horizontalAccuracy, 500) {
      lookup?.cancel()
      finishBackgroundTask()
      return
    }
    lookup?.cancel()
    if backgroundTask == .invalid {
      backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Dauam prayer city") { [weak self] in
        self?.lookup?.cancel()
        self?.finishBackgroundTask()
      }
    }
    lookup = Task { @MainActor in
      // Superseded requests leave the background allowance to the latest one.
      defer { if !Task.isCancelled { finishBackgroundTask() } }
      await refresh(from: current, coordinate: coordinate, accuracy: location.horizontalAccuracy)
    }
  }

  private func finishBackgroundTask() {
    guard backgroundTask != .invalid else { return }
    UIApplication.shared.endBackgroundTask(backgroundTask)
    backgroundTask = .invalid
  }

  @MainActor
  private func refresh(from current: BackgroundPrayerCity, coordinate: CLLocationCoordinate2D, accuracy: Double) async {
    let lat = coordinate.latitude
    let lng = coordinate.longitude
    guard !cities.isEmpty else { return }
    guard let city = BackgroundPrayerCity.destination(from: current, cities: cities,
      latitude: lat, longitude: lng, accuracy: accuracy,
      language: defaults.string(forKey: "flutter.lang") ?? "ru"),
      enabled, authorized, !Task.isCancelled else { return }

    let now = Date()
    var calendar = Calendar(identifier: .gregorian)
    let local = city.source == "local"
    calendar.timeZone = local ? .current : BackgroundCitySchedule.kazakhstanZone
    let year = calendar.component(.year, from: now)
    guard let first = await schedule(city: city, year: year) else { return }
    calendar.timeZone = first.timeZone
    let end = calendar.date(byAdding: .day, value: 13, to: now) ?? now
    let nextYear = calendar.component(.year, from: end)
    var days = first.days
    if nextYear > year, let second = await schedule(city: city, year: nextYear) {
      days.merge(second.days) { old, _ in old }
    }
    guard enabled, authorized, !Task.isCancelled,
      BackgroundPrayerCity.selected(in: defaults) == current else { return }
    let language = defaults.string(forKey: "flutter.lang") ?? "ru"
    let schedule = BackgroundCitySchedule(days: days, timeZone: first.timeZone)
    guard let snapshot = schedule.snapshot(city: city, language: language, now: Date(),
      previous: DauamWatchSnapshotStore.load()),
      let data = try? JSONEncoder().encode(snapshot),
      let json = String(data: data, encoding: .utf8),
      WidgetDataManager.publish(snapshot: json) else { return }
    city.store(in: defaults)
    defaults.set(true, forKey: updatedCityKey)
    channel?.invokeMethod("cityChanged", arguments: nil)
  }

  private func schedule(city: BackgroundPrayerCity, year: Int) async -> BackgroundCitySchedule? {
    let key = BackgroundCitySchedule.cacheKey(city: city, year: year)
    let local = city.source == "local"
    if let cached = defaults.string(forKey: key)?.data(using: .utf8),
      let rows = try? JSONDecoder().decode([String: [Int]].self, from: cached),
      let zone = local ? defaults.string(forKey: key + ":zone").flatMap(TimeZone.init(identifier:))
        : BackgroundCitySchedule.kazakhstanZone {
      return .init(days: rows, timeZone: zone)
    }
    let address = local
      ? "https://api.aladhan.com/v1/calendar/\(year)?latitude=\(city.latitude)&longitude=\(city.longitude)&school=1"
      : "https://api.muftyat.kz/prayer-times/\(year)/\(city.latitude)/\(city.longitude)"
    guard let url = URL(string: address) else { return nil }
    do {
      let request = URLRequest(url: url, timeoutInterval: 8)
      let (data, response) = try await URLSession.shared.data(for: request)
      guard (response as? HTTPURLResponse)?.statusCode == 200,
        let result = try BackgroundCitySchedule.decode(data, local: local),
        let encoded = try? JSONEncoder().encode(result.days) else { return nil }
      defaults.set(String(data: encoded, encoding: .utf8), forKey: key)
      if local { defaults.set(result.timeZone.identifier, forKey: key + ":zone") }
      return result
    } catch { return nil }
  }
}
