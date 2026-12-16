import SwiftUI
import MapKit
import CoreLocation

/// 轨迹地图（对齐 Android `ElderLocationRecordsActivity` 的高德地图轨迹线）。
///
/// 2026-12-15（第 159 轮）：补第 2 个交互缺口。
/// Android 原文：「按设置的间隔采集轨迹，离开家 100 米才开始记录；
/// **地图来自高德**，无网络时只显示轨迹。」
///
/// ## 为什么用 `MKMapView` 而不是 SwiftUI 的 `Map`
///
/// 工程 `deploymentTarget.iOS = 16.0`。
/// SwiftUI 的 `MapPolyline` / `MapContentBuilder` 需要 **iOS 17**，
/// 在 iOS 16 上无法编译。
///
/// 所以用 `UIViewRepresentable` 包一层 `MKMapView`，
/// 通过 `MKPolyline` 画轨迹、`MKPointAnnotation` 标首尾点 —— iOS 16 完全支持。
///
/// ⚠️ Windows 无 Xcode，本文件为静态实现，编译结论只能来自 CI。
struct TrackMapView: UIViewRepresentable {
    /// 按时间顺序排列的轨迹点。
    let points: [CLLocationCoordinate2D]
    /// 高度（默认 220，与 Android 的地图卡接近）。
    var height: CGFloat = 220

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.showsCompass = false
        map.pointOfInterestFilter = .excludingAll
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations)
        guard !points.isEmpty else { return }

        // 轨迹线
        if points.count >= 2 {
            let line = MKPolyline(coordinates: points, count: points.count)
            map.addOverlay(line)
        }

        // 起点 / 终点标注（让用户一眼看出方向）
        let start = MKPointAnnotation()
        start.coordinate = points[0]
        start.title = "起点"
        map.addAnnotation(start)

        if points.count >= 2, let last = points.last {
            let end = MKPointAnnotation()
            end.coordinate = last
            end.title = "最新"
            map.addAnnotation(end)
        }

        // 缩放到能看全整条轨迹
        let rect = polylineRect(points)
        map.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 28, left: 28,
                                                             bottom: 28, right: 28),
                              animated: false)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// 用点集算外接矩形；单点时给一个约 400m 的视野，避免缩放到街道级。
    private func polylineRect(_ pts: [CLLocationCoordinate2D]) -> MKMapRect {
        var rect = MKMapRect.null
        for p in pts {
            let point = MKMapPoint(p)
            rect = rect.union(MKMapRect(x: point.x, y: point.y, width: 0, height: 0))
        }
        if rect.isNull || (rect.size.width < 1 && rect.size.height < 1) {
            let point = MKMapPoint(pts[0])
            let pad: Double = 400
            return MKMapRect(x: point.x - pad, y: point.y - pad,
                             width: pad * 2, height: pad * 2)
        }
        return rect
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView,
                     rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let line = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: line)
            renderer.strokeColor = UIColor.systemPurple
            renderer.lineWidth = 4
            renderer.lineCap = .round
            return renderer
        }
    }
}
