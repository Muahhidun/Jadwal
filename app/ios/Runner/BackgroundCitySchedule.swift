import Foundation

struct BackgroundPrayerCity: Decodable, Equatable {
  let name: String
  let latitude: String
  let longitude: String
  let region: String
  let source: String

  enum CodingKeys: String, CodingKey {
    case name = "t", latitude = "lat", longitude = "lng", region = "r"
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    name = try values.decode(String.self, forKey: .name)
    latitude = try values.decode(String.self, forKey: .latitude)
    longitude = try values.decode(String.self, forKey: .longitude)
    region = try values.decodeIfPresent(String.self, forKey: .region) ?? ""
    source = ""
  }

  init(name: String, latitude: String, longitude: String, region: String = "", source: String = "") {
    self.name = name
    self.latitude = latitude
    self.longitude = longitude
    self.region = region
    self.source = source
  }

  static let defaultCity = Self(name: "Алматы", latitude: "43.238293", longitude: "76.945465", region: "Алматы")

  static func selected(in defaults: UserDefaults) -> Self {
    .init(
      name: defaults.string(forKey: "flutter.cityName") ?? defaultCity.name,
      latitude: defaults.string(forKey: "flutter.cityLatStr") ?? defaultCity.latitude,
      longitude: defaults.string(forKey: "flutter.cityLngStr") ?? defaultCity.longitude,
      region: defaults.string(forKey: "flutter.cityRegion") ?? defaultCity.region,
      source: defaults.string(forKey: "flutter.citySource") ?? ""
    )
  }

  func store(in defaults: UserDefaults) {
    defaults.set(name, forKey: "flutter.cityName")
    defaults.set(latitude, forKey: "flutter.cityLatStr")
    defaults.set(longitude, forKey: "flutter.cityLngStr")
    defaults.set(region, forKey: "flutter.cityRegion")
    defaults.set(source, forKey: "flutter.citySource")
  }

  func distance(toLat lat: Double, lng: Double) -> Double {
    guard let cityLat = Double(latitude), let cityLng = Double(longitude) else { return .infinity }
    let radians = Double.pi / 180
    let dLat = (cityLat - lat) * radians
    let dLng = (cityLng - lng) * radians
    let a = pow(sin(dLat / 2), 2) + cos(lat * radians) * cos(cityLat * radians) * pow(sin(dLng / 2), 2)
    return 12_742 * asin(sqrt(max(0, min(1, a))))
  }

  static func destination(from current: Self, cities: [Self], latitude: Double,
                          longitude: Double, accuracy: Double, language: String) -> Self? {
    var nearest: Self?
    var distance = Double.infinity
    for candidate in cities {
      let km = candidate.distance(toLat: latitude, lng: longitude)
      if km < distance { nearest = candidate; distance = km }
    }
    guard let nearest else { return nil }
    let currentDistance = current.distance(toLat: latitude, lng: longitude)
    if distance <= 120 {
      if nearest == current || (current.source != "local" && currentDistance - distance <= max(0.5, accuracy / 1000)) {
        return nil
      }
      return nearest
    }
    guard current.source != "local" || currentDistance >= 50 else { return nil }
    // Only rounded coordinates go to the outside-Kazakhstan schedule service.
    return .init(name: language == "kz" ? "Қазіргі орын" : "Текущее место",
      latitude: String(format: "%.2f", latitude), longitude: String(format: "%.2f", longitude), source: "local")
  }

  func displayName(language: String) -> String {
    guard language != "kz", source != "local" else { return name }
    let canonical = name.replacingOccurrences(of: #"\s+қаласы$"#, with: "", options: [.regularExpression, .caseInsensitive])
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let names = [
      "Екібастұз": "Экибастуз", "Қарағанды": "Караганда", "Ақтөбе": "Актобе",
      "Өскемен": "Усть-Каменогорск", "Орал": "Уральск", "Петропавл": "Петропавловск",
      "Көкшетау": "Кокшетау", "Қостанай": "Костанай", "Талдықорған": "Талдыкорган",
      "Түркістан": "Туркестан", "Қызылорда": "Кызылорда", "Жезқазған": "Жезказган", "Қонаев": "Конаев",
    ]
    if let name = names[canonical] { return name }
    let from = Array("ӘәҒғҚқҢңӨөҰұҮүҺһІі")
    let to = Array("АаГгКкНнОоУуУуХхИи")
    let letters = Dictionary(uniqueKeysWithValues: zip(from, to))
    return String(canonical.map { letters[$0] ?? $0 })
  }
}

struct BackgroundCitySchedule {
  static let prayers = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
  static let kazakhstanZone = TimeZone(identifier: "Asia/Almaty")!
  let days: [String: [Int]]
  let timeZone: TimeZone

  private struct MuftyatResponse: Decodable { let result: [[String: String]] }
  private struct AladhanResponse: Decodable {
    struct Day: Decodable {
      struct DayDate: Decodable {
        struct Gregorian: Decodable { let date: String }
        let gregorian: Gregorian
      }
      struct Metadata: Decodable { let timezone: String }
      let timings: [String: String]
      let date: DayDate
      let meta: Metadata
    }
    let data: [String: [Day]]
  }

  static func decode(_ data: Data, local: Bool) throws -> Self? {
    var days = [String: [Int]]()
    if !local {
      let rows = try JSONDecoder().decode(MuftyatResponse.self, from: data).result
      for row in rows {
        if let date = row["Date"], let values = parseTimes(prayers.map { row[$0] }) {
          days[date] = values
        }
      }
      return days.isEmpty ? nil : Self(days: days, timeZone: kazakhstanZone)
    }
    let rows = try JSONDecoder().decode(AladhanResponse.self, from: data).data.values.flatMap { $0 }
    guard let zone = rows.first.flatMap({ TimeZone(identifier: $0.meta.timezone) }) else { return nil }
    for row in rows {
      let parts = row.date.gregorian.date.split(separator: "-")
      if parts.count == 3, let values = parseTimes(prayers.map({ row.timings[$0.capitalized] })) {
        days["\(parts[2])-\(parts[1])-\(parts[0])"] = values
      }
    }
    return days.isEmpty ? nil : Self(days: days, timeZone: zone)
  }

  private static func parseTimes(_ values: [String?]) -> [Int]? {
    let minutes = values.compactMap { value -> Int? in
      guard let time = value?.split(separator: " ").first else { return nil }
      let parts = time.split(separator: ":")
      guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]),
        (0..<24).contains(h), (0..<60).contains(m) else { return nil }
      return h * 60 + m
    }
    return validTimes(minutes) ? minutes : nil
  }

  private static func validTimes(_ minutes: [Int]) -> Bool {
    minutes.count == prayers.count && minutes.allSatisfy { (0..<1440).contains($0) }
  }

  static func cacheKey(city: BackgroundPrayerCity, year: Int) -> String {
    "flutter.pt:\(city.latitude),\(city.longitude):\(year)"
  }

  static func dateKey(_ date: Date, calendar: Calendar) -> String {
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
  }

  func snapshot(city: BackgroundPrayerCity, language: String, now: Date,
                previous: DauamWatchSnapshot) -> DauamWatchSnapshot? {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let titles = language == "kz" ? ["Таң", "Күн шығуы", "Бесін", "Екінті", "Ақшам", "Құптан"]
      : ["Фаджр", "Восход", "Зухр", "Аср", "Магриб", "Иша"]
    var points = [DauamWatchPrayer]()
    let today = calendar.startOfDay(for: now)
    for offset in 0..<14 {
      guard let date = calendar.date(byAdding: .day, value: offset, to: today),
            let times = days[Self.dateKey(date, calendar: calendar)], Self.validTimes(times) else { break }
      for (index, minute) in times.enumerated() {
        guard let time = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: date) else { return nil }
        points.append(.init(id: Self.prayers[index], title: titles[index],
          time: String(format: "%02d:%02d", minute / 60, minute % 60),
          timestamp: time.timeIntervalSince1970, isTomorrow: offset > 0))
      }
    }
    guard points.count >= 12 else { return nil }
    let tasks = previous.hasCurrentTasks(at: now) &&
      calendar.isDate(now, inSameDayAs: Date(timeIntervalSince1970: previous.generatedAt))
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: language == "kz" ? "kk_KZ" : "ru_RU")
    formatter.timeZone = timeZone
    formatter.dateFormat = "d MMMM"
    return .init(schemaVersion: 2, generatedAt: max(1, previous.generatedAt), language: language,
      city: city.displayName(language: language),
      dateLabel: tasks && previous.language == language ? previous.dateLabel : formatter.string(from: now),
      prayers: points, tasks: tasks ? previous.tasks : [], taskDone: tasks ? previous.taskDone : 0,
      taskTotal: tasks ? previous.taskTotal : 0, lat: Double(city.latitude), lng: Double(city.longitude),
      updatedAt: now.timeIntervalSince1970)
  }
}
