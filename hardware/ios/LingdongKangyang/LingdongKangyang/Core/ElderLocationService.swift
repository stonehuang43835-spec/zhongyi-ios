import CoreLocation
import Foundation

/// iOS 老人外出定位：CoreLocation 后台定位，每 30 分钟采样；离开家庭位置并移动时上报。
/// 需要 UIBackgroundModes=location、NSLocationAlwaysAndWhenInUseUsageDescription。
/// Windows 无 Xcode，未编译验证。
final class ElderLocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = ElderLocationService()

    @Published private(set) var running = false
    @Published private(set) var status = "未开启"
    @Published private(set) var lastReportText = ""

    private let manager = CLLocationManager()
    private var timer: Timer?
    private var memberId = ""
    private var memberName = ""
    private var token = ""
    private var language = "zh-CN"
    private var homeLat = 0.0
    private var homeLng = 0.0
    private var radius = 300.0
    private var intervalMinutes = 30
    private var lastReportAt = Date.distantPast
    private var busy = false

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 50
        manager.activityType = .other
        manager.pausesLocationUpdatesAutomatically = false
    }

    var currentMemberId: String { memberId }

    func configure(memberId: String, memberName: String, setting: [String: Any], token: String, language: String) {
        self.memberId = memberId
        self.memberName = memberName
        self.token = token
        self.language = language
        homeLat = setting.num("home_lat") ?? 0
        homeLng = setting.num("home_lng") ?? 0
        radius = setting.num("radius_m") ?? 300
        intervalMinutes = max(10, min(120, setting.integer("interval_minutes") ?? 30))
        UserDefaults.standard.set(memberId, forKey: "elder_location.member_id")
        UserDefaults.standard.set(homeLat, forKey: "elder_location.home_lat")
        UserDefaults.standard.set(homeLng, forKey: "elder_location.home_lng")
        UserDefaults.standard.set(radius, forKey: "elder_location.radius")
    }

    func start() {
        guard !memberId.isEmpty else {
            status = "未选择老人"
            return
        }
        guard CLLocationManager.locationServicesEnabled() else {
            status = "系统定位已关闭"
            return
        }
        let authorization = manager.authorizationStatus
        if authorization == .notDetermined {
            manager.requestAlwaysAuthorization()
        }
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
        running = true
        status = "后台定位中，按设置间隔记录"
        schedule()
        sample()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        manager.stopUpdatingLocation()
        running = false
        status = "未开启"
    }

    func sample() {
        guard running else { return }
        manager.requestLocation()
    }

    private func schedule() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(intervalMinutes * 60), repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.sample() }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        if status == .authorizedAlways || status == .authorizedWhenInUse {
            if running { manager.startUpdatingLocation() }
        } else if status == .denied || status == .restricted {
            self.status = "定位权限被拒绝"
            stop()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last, running, !busy else { return }
        guard Date().timeIntervalSince(lastReportAt) >= TimeInterval(intervalMinutes * 60) else { return }
        let home = CLLocation(latitude: homeLat, longitude: homeLng)
        let distance = home.distance(from: location)
        let moving = distance > radius || location.speed > 0.6
        guard moving else {
            status = "在家附近，未记录"
            return
        }
        busy = true
        let body: [String: Any] = [
            "lat": location.coordinate.latitude,
            "lng": location.coordinate.longitude,
            "accuracy_m": max(0, location.horizontalAccuracy),
            "speed_mps": max(0, location.speed),
            "is_moving": true,
            "recorded_at": ISO8601DateFormatter().string(from: Date())
        ]
        Task {
            do {
                try await APIClient.postLocationRecord(memberId: memberId, body: body,
                                                       token: token, language: language)
                await MainActor.run {
                    self.lastReportAt = Date()
                    self.lastReportText = "最近记录：\(Date().formatted(date: .omitted, time: .shortened))"
                    self.status = "位置已记录并通知家人"
                    self.busy = false
                }
            } catch {
                await MainActor.run {
                    self.status = "位置上报失败：\(error.localizedDescription)"
                    self.busy = false
                }
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        status = "定位失败：\(error.localizedDescription)"
    }
}
