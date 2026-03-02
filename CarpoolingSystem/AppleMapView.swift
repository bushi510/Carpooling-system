import SwiftUI
import MapKit
import CoreLocation

// MARK: - 增强版 Apple Maps 组件
struct AppleMapView: UIViewRepresentable {
    
    // 地图模式枚举
    enum MapMode: Equatable {
        case route(start: String, end: String) // 路线模式：显示路径
        case selection                         // 选点模式：拖动地图选址
        case display                           // 纯展示模式
    }
    
    // MARK: - 属性
    var mode: MapMode
    @Binding var region: MKCoordinateRegion      // 地图区域绑定
    @Binding var selectedLocationName: String    // 选点模式下回传的地址名称
    
    // 初始化方法
    init(mode: MapMode,
         region: Binding<MKCoordinateRegion> = .constant(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 22.1987, longitude: 113.5439), span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01))),
         selectedLocationName: Binding<String> = .constant("")) {
        self.mode = mode
        self._region = region
        self._selectedLocationName = selectedLocationName
    }
    
    func makeUIView(context: Context) -> UIView {
        // 1. 创建容器视图 (用于叠加 UI 控件)
        let containerView = UIView()
        
        // 2. 创建 MKMapView
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.translatesAutoresizingMaskIntoConstraints = false
        // 允许地图旋转和俯仰 (3D效果)
        mapView.isPitchEnabled = true
        mapView.isRotateEnabled = true
        
        containerView.addSubview(mapView)
        
        // 3. 布局 MapView
        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: containerView.topAnchor),
            mapView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            mapView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor)
        ])
        
        // 4. 根据模式添加额外的 UI 元素
        
        // --- 选点模式：添加中心固定大头针 ---
        if case .selection = mode {
            let pinImageView = UIImageView(image: UIImage(systemName: "mappin.circle.fill"))
            pinImageView.tintColor = .systemRed
            pinImageView.contentMode = .scaleAspectFit
            pinImageView.translatesAutoresizingMaskIntoConstraints = false
            // 给大头针加个阴影，更有立体感
            pinImageView.layer.shadowColor = UIColor.black.cgColor
            pinImageView.layer.shadowOpacity = 0.3
            pinImageView.layer.shadowOffset = CGSize(width: 0, height: 2)
            pinImageView.layer.shadowRadius = 2
            
            containerView.addSubview(pinImageView)
            
            NSLayoutConstraint.activate([
                pinImageView.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
                // 大头针针尖对准中心 (稍微往上提一点，让针尖刚好在十字中心)
                pinImageView.bottomAnchor.constraint(equalTo: containerView.centerYAnchor),
                pinImageView.widthAnchor.constraint(equalToConstant: 40),
                pinImageView.heightAnchor.constraint(equalToConstant: 40)
            ])
        }
        
        // --- 通用：添加“定位我的位置”悬浮按钮 (仿 Apple Maps) ---
        let locationButton = UIButton(type: .system)
        locationButton.setImage(UIImage(systemName: "location.fill"), for: .normal)
        locationButton.backgroundColor = .white
        locationButton.tintColor = .systemBlue
        locationButton.layer.cornerRadius = 8
        locationButton.layer.shadowColor = UIColor.black.cgColor
        locationButton.layer.shadowOpacity = 0.2
        locationButton.layer.shadowOffset = CGSize(width: 0, height: 2)
        locationButton.layer.shadowRadius = 4
        locationButton.translatesAutoresizingMaskIntoConstraints = false
        
        // 绑定点击事件
        locationButton.addTarget(context.coordinator, action: #selector(Coordinator.centerToUserLocation), for: .touchUpInside)
        
        containerView.addSubview(locationButton)
        
        NSLayoutConstraint.activate([
            locationButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            locationButton.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -30), // 留出一点底部空间
            locationButton.widthAnchor.constraint(equalToConstant: 44),
            locationButton.heightAnchor.constraint(equalToConstant: 44)
        ])
        
        // 将 mapView 存入 coordinator 方便调用
        context.coordinator.mapView = mapView
        
        return containerView
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // 获取内部的 MapView
        guard let mapView = uiView.subviews.first(where: { $0 is MKMapView }) as? MKMapView else { return }
        
        switch mode {
        case .route(let start, let end):
            // 路线模式：避免重复规划
            if context.coordinator.lastStart != start || context.coordinator.lastEnd != end {
                context.coordinator.planRoute(mapView: mapView, start: start, end: end)
                context.coordinator.lastStart = start
                context.coordinator.lastEnd = end
            }
            
        case .selection:
            // 选点模式：如果外部 region 变化（比如定位成功），更新地图中心
            // 但如果是用户正在拖动，不要干扰
            if !context.coordinator.isMapMoving {
                let currentCenter = mapView.region.center
                let diffLat = abs(currentCenter.latitude - region.center.latitude)
                let diffLon = abs(currentCenter.longitude - region.center.longitude)
                
                // 只有差异较大时才更新，防止死循环
                if diffLat > 0.0001 || diffLon > 0.0001 {
                    mapView.setRegion(region, animated: true)
                }
            }
            
        case .display:
            mapView.setRegion(region, animated: true)
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    // MARK: - Coordinator (逻辑核心)
    class Coordinator: NSObject, MKMapViewDelegate {
        var parent: AppleMapView
        var mapView: MKMapView?
        
        // 用于防止路线重复规划
        var lastStart: String?
        var lastEnd: String?
        
        // 用于选点防抖
        var isMapMoving = false
        private var geocodeWorkItem: DispatchWorkItem?
        
        init(_ parent: AppleMapView) {
            self.parent = parent
        }
        
        // MARK: - Action: 定位到用户位置
        @objc func centerToUserLocation() {
            guard let mapView = mapView, let userLocation = mapView.userLocation.location else { return }
            let region = MKCoordinateRegion(center: userLocation.coordinate, latitudinalMeters: 1000, longitudinalMeters: 1000)
            mapView.setRegion(region, animated: true)
            
            // 如果是选点模式，定位后也要触发反向地理编码
            if case .selection = parent.mode {
                reverseGeocode(coordinate: userLocation.coordinate)
            }
        }
        
        // MARK: - Delegate: 地图移动监听 (核心选点逻辑)
        func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
            isMapMoving = true
        }
        
        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            isMapMoving = false
            
            // 只有选点模式才进行反向地理编码
            if case .selection = parent.mode {
                // 更新外部绑定的 region
                DispatchQueue.main.async {
                    self.parent.region = mapView.region
                }
                
                // 防抖处理：停止移动 0.5 秒后才解析地址，节省资源
                geocodeWorkItem?.cancel()
                let item = DispatchWorkItem { [weak self] in
                    self?.reverseGeocode(coordinate: mapView.centerCoordinate)
                }
                geocodeWorkItem = item
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: item)
            }
        }
        
        // MARK: - Helper: 反向地理编码 (坐标 -> 地址)
        func reverseGeocode(coordinate: CLLocationCoordinate2D) {
            let geocoder = CLGeocoder()
            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            
            geocoder.reverseGeocodeLocation(location) { placemarks, error in
                guard let place = placemarks?.first else { return }
                
                // 拼接地址：地标名 > 街道 > 城市
                var address = ""
                if let name = place.name { address += name }
                else if let thoroughfare = place.thoroughfare { address += thoroughfare }
                
                DispatchQueue.main.async {
                    // 更新绑定的文字
                    self.parent.selectedLocationName = address
                }
            }
        }
        
        // MARK: - Helper: 路线规划
        func planRoute(mapView: MKMapView, start: String, end: String) {
            // 清除旧覆盖物
            mapView.removeAnnotations(mapView.annotations)
            mapView.removeOverlays(mapView.overlays)
            
            let geocoder = CLGeocoder()
            
            // 1. 解析起点
            geocoder.geocodeAddressString(start) { startPlacemarks, _ in
                guard let startLoc = startPlacemarks?.first?.location?.coordinate else { return }
                
                // 2. 解析终点
                geocoder.geocodeAddressString(end) { endPlacemarks, _ in
                    guard let endLoc = endPlacemarks?.first?.location?.coordinate else { return }
                    
                    // 添加大头针
                    let startAnn = MKPointAnnotation()
                    startAnn.coordinate = startLoc
                    startAnn.title = "起点"
                    
                    let endAnn = MKPointAnnotation()
                    endAnn.coordinate = endLoc
                    endAnn.title = "终点"
                    
                    mapView.addAnnotations([startAnn, endAnn])
                    
                    // 3. 请求路线
                    let request = MKDirections.Request()
                    request.source = MKMapItem(placemark: MKPlacemark(coordinate: startLoc))
                    request.destination = MKMapItem(placemark: MKPlacemark(coordinate: endLoc))
                    request.transportType = .automobile
                    
                    let directions = MKDirections(request: request)
                    directions.calculate { response, _ in
                        guard let route = response?.routes.first else { return }
                        mapView.addOverlay(route.polyline)
                        
                        // 自动缩放以包含路线
                        let rect = route.polyline.boundingMapRect
                        mapView.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 100, left: 50, bottom: 100, right: 50), animated: true)
                    }
                }
            }
        }
        
        // MARK: - Delegate: 渲染路线样式
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = .systemBlue // 经典的苹果蓝
                renderer.lineWidth = 6
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer()
        }
        
        // MARK: - Delegate: 自定义大头针视图
        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            
            let identifier = "Pin"
            var annotationView = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
            
            if annotationView == nil {
                annotationView = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: identifier)
                annotationView?.canShowCallout = true
            } else {
                annotationView?.annotation = annotation
            }
            
            // 根据标题设置颜色
            if let title = annotation.title {
                if title == "起点" {
                    annotationView?.markerTintColor = .systemGreen
                    annotationView?.glyphImage = UIImage(systemName: "car.fill")
                } else {
                    annotationView?.markerTintColor = .systemRed
                    annotationView?.glyphImage = UIImage(systemName: "flag.checkered")
                }
            }
            
            return annotationView
        }
    }
}
