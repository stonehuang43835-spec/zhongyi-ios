import SwiftUI

/// 首页天气数据：对照 Android `HomeWeather`（Open-Meteo，城市来自档案，失败保留旧缓存）。
struct WeatherInfo {
    var city: String
    var desc: String
    var temperature: Int
    var apparent: Int
    var humidity: Int
    var wind: Int
    var high: Int
    var low: Int
    var aqiText: String
    var rhythm: String
    var dress: String
    var personal: String
    var updatedText: String
}

enum WeatherPeriod {
    case dawn, morning, noon, afternoon, dusk, night

    static func current(_ date: Date = Date()) -> WeatherPeriod {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5..<9: return .dawn
        case 9..<12: return .morning
        case 12..<14: return .noon
        case 14..<18: return .afternoon
        case 18..<21: return .dusk
        default: return .night
        }
    }

    var title: String {
        switch self {
        case .dawn: return "清晨"
        case .morning: return "上午"
        case .noon: return "午间"
        case .afternoon: return "午后"
        case .dusk: return "傍晚"
        case .night: return "夜间"
        }
    }

    var icon: String {
        switch self {
        case .dawn: return "sunrise.fill"
        case .morning: return "sun.max.fill"
        case .noon: return "sun.max.fill"
        case .afternoon: return "cloud.sun.fill"
        case .dusk: return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .dawn: return [Color(red: 1.0, green: 0.93, blue: 0.85), Color(red: 0.85, green: 0.90, blue: 1.0)]
        case .morning: return [Color(red: 0.92, green: 0.96, blue: 1.0), Color(red: 0.98, green: 0.95, blue: 1.0)]
        case .noon: return [Color(red: 0.95, green: 0.97, blue: 1.0), Color(red: 0.99, green: 0.93, blue: 0.88)]
        case .afternoon: return [Color(red: 0.93, green: 0.96, blue: 1.0), Color(red: 0.96, green: 0.95, blue: 0.99)]
        case .dusk: return [Color(red: 1.0, green: 0.92, blue: 0.90), Color(red: 0.88, green: 0.90, blue: 1.0)]
        case .night: return [Color(red: 0.86, green: 0.88, blue: 0.97), Color(red: 0.72, green: 0.76, blue: 0.92)]
        }
    }
}

/// 首页天气卡：时段标签 / 城市与天气 / 温度与场景 / 今日节奏 / 分隔 / 穿衣建议 / 个性化 / 更新时间。
struct HomeWeatherCard: View {
    let weather: WeatherInfo?
    let loading: Bool

    private var period: WeatherPeriod { .current() }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let weather {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(period.title) · 天气与穿衣")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(Tokens.purpleDeep)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(weather.city)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text(weather.desc)
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                        }
                        Text("体感 \(weather.apparent)°C · 最高 \(weather.high)° / 最低 \(weather.low)° · 空气 \(weather.aqiText)")
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    HStack(alignment: .center, spacing: 10) {
                        Text("\(weather.temperature)°")
                            .font(.system(size: 34, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                        Image(systemName: period.icon)
                            .font(.system(size: 30))
                            .foregroundStyle(Tokens.purple.opacity(0.65))
                            .frame(width: 86, height: 76)
                    }
                }
                Text(weather.rhythm)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                Rectangle().fill(Color.black.opacity(0.09)).frame(height: 1).padding(.top, 10)
                Text(weather.dress)
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                if !weather.personal.isEmpty {
                    Text(weather.personal)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.purpleDeep)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                Text(weather.updatedText)
                    .font(.system(size: 9))
                    .foregroundStyle(Tokens.muted)
                    .padding(.top, 6)
            } else {
                HStack(spacing: 12) {
                    Image(systemName: period.icon)
                        .font(.system(size: 26))
                        .foregroundStyle(Tokens.purple.opacity(0.6))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(period.title) · 天气与穿衣")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(Tokens.purpleDeep)
                        Text(loading ? "正在获取天气…" : "天气暂不可用，下拉刷新重试")
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.sub)
                    }
                    Spacer()
                }
            }
        }
        .padding(16)
        .background(
            LinearGradient(colors: period.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Tokens.border, lineWidth: 1))
    }
}

@MainActor
final class HomeWeatherService {
    static let shared = HomeWeatherService()

    private var cache: (info: WeatherInfo, city: String, at: Date)?

    func load(city rawCity: String?, personal: String, language: String) async -> WeatherInfo? {
        let city = normalize(rawCity)
        if let cache, Date().timeIntervalSince(cache.at) < 30 * 60, cache.city == city {
            return cache.info
        }
        if DemoMode.isEnabled {
            let info = Self.demo(city: city.isEmpty ? "中山市" : city, personal: personal)
            cache = (info, city, Date())
            return info
        }
        if city.isEmpty {
            return cache?.info
        }
        do {
            guard let place = try await Self.geocode(city) else { return cache?.info }
            guard let info = try await Self.fetch(city: place.name, lat: place.lat, lon: place.lon, personal: personal, language: language) else {
                return cache?.info
            }
            cache = (info, city, Date())
            return info
        } catch {
            return cache?.info
        }
    }

    private func normalize(_ city: String?) -> String {
        var value = (city ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in ["市", "地区", "区", "县"] where value.hasSuffix(suffix) {
            value.removeLast(suffix.count)
            break
        }
        return value
    }

    private static func geocode(_ city: String) async throws -> (name: String, lat: Double, lon: Double)? {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: city),
            URLQueryItem(name: "count", value: "5"),
            URLQueryItem(name: "language", value: "zh"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components?.url else { return nil }
        let (data, _) = try await URLSession.shared.data(from: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = root["results"] as? [[String: Any]],
              let first = results.first,
              let lat = first["latitude"] as? Double,
              let lon = first["longitude"] as? Double else { return nil }
        let name = first["name"] as? String ?? city
        return (name, lat, lon)
    }

    private static func fetch(city: String, lat: Double, lon: Double, personal: String, language: String) async throws -> WeatherInfo? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(lat)),
            URLQueryItem(name: "longitude", value: String(lon)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,precipitation,weather_code"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else { return nil }
        let (data, _) = try await URLSession.shared.data(from: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = root["current"] as? [String: Any] else { return nil }
        let temperature = Int((current["temperature_2m"] as? Double ?? 0).rounded())
        let apparent = Int((current["apparent_temperature"] as? Double ?? 0).rounded())
        let humidity = Int((current["relative_humidity_2m"] as? Double ?? 0).rounded())
        let wind = Int((current["wind_speed_10m"] as? Double ?? 0).rounded())
        let code = current["weather_code"] as? Int ?? 0
        let daily = root["daily"] as? [String: Any]
        let high = Int(((daily?["temperature_2m_max"] as? [Double])?.first ?? Double(temperature)).rounded())
        let low = Int(((daily?["temperature_2m_min"] as? [Double])?.first ?? Double(temperature)).rounded())
        let aqi = await airQuality(lat: lat, lon: lon)
        return build(city: city, desc: describe(code), temperature: temperature, apparent: apparent,
                     humidity: humidity, wind: wind, high: high, low: low,
                     aqiText: aqi, personal: personal)
    }

    private static func airQuality(lat: Double, lon: Double) async -> String {
        var components = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(lat)),
            URLQueryItem(name: "longitude", value: String(lon)),
            URLQueryItem(name: "current", value: "us_aqi")
        ]
        guard let url = components?.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = root["current"] as? [String: Any],
              let value = current["us_aqi"] as? Double else { return "未知" }
        switch value {
        case ..<51: return "优"
        case ..<101: return "良"
        case ..<151: return "轻度污染"
        case ..<201: return "中度污染"
        default: return "重度污染"
        }
    }

    private static func describe(_ code: Int) -> String {
        switch code {
        case 0: return "晴"
        case 1...3: return "多云"
        case 45, 48: return "雾"
        case 51...57: return "毛毛雨"
        case 61...65: return "雨"
        case 66, 67: return "冻雨"
        case 71...77: return "雪"
        case 80...82: return "阵雨"
        case 85, 86: return "阵雪"
        case 95...99: return "雷阵雨"
        default: return "阴"
        }
    }

    private static func build(city: String, desc: String, temperature: Int, apparent: Int,
                              humidity: Int, wind: Int, high: Int, low: Int,
                              aqiText: String, personal: String) -> WeatherInfo {
        let dress: String
        switch apparent {
        case 30...: dress = "短袖、透气衣物，注意防晒和补水。"
        case 26...29: dress = "短袖或薄长袖，室内外温差大时带件外套。"
        case 20...25: dress = "薄外套或长袖，早晚加一件。"
        case 14...19: dress = "外套加长袖，注意保暖别着凉。"
        case 6...13: dress = "厚外套或毛衣，出门戴围巾。"
        default: dress = "羽绒服、围巾和手套，尽量减少户外停留。"
        }
        let period = WeatherPeriod.current()
        var rhythm: String
        switch period {
        case .dawn: rhythm = "清晨 \(apparent)°C，全天 \(low)–\(high)°C。晨起先喝温水，活动前热身。"
        case .morning: rhythm = "上午 \(apparent)°C，全天 \(low)–\(high)°C。适合散步或做轻家务，注意补水。"
        case .noon: rhythm = "午间 \(apparent)°C，湿度 \(humidity)%。饭后慢走十分钟，午休不超过半小时。"
        case .afternoon: rhythm = "午后 \(apparent)°C，风 \(wind) km/h。避免正午暴晒，活动选在阴凉处。"
        case .dusk: rhythm = "傍晚 \(apparent)°C，全天 \(low)–\(high)°C。晚饭七分饱，饭后慢走有助睡眠。"
        case .night: rhythm = "夜间 \(apparent)°C，湿度 \(humidity)%。睡前少看屏幕，泡脚十分钟更好入睡。"
        }
        if humidity >= 80 { rhythm += " 湿度偏高，注意通风。" }
        let updated = DateFormatter()
        updated.dateFormat = "HH:mm"
        return WeatherInfo(city: city, desc: desc, temperature: temperature, apparent: apparent,
                           humidity: humidity, wind: wind, high: high, low: low, aqiText: aqiText,
                           rhythm: rhythm, dress: dress, personal: personal,
                           updatedText: "更新于 \(updated.string(from: Date()))")
    }

    private static func demo(city: String, personal: String) -> WeatherInfo {
        build(city: city, desc: "阴", temperature: 28, apparent: 31, humidity: 78, wind: 9,
              high: 29, low: 19, aqiText: "轻度污染", personal: personal)
    }
}
