import SwiftUI
import MapKit
import CoreLocation

// MARK: - 全局设计扩展 (Design System)
// 这一部分定义了统一的 UI 风格，让整个 App 看起来协调
extension View {
    // 现代卡片风格：白色背景 + 柔和阴影
    func modernCardStyle() -> some View {
        self.padding()
            .background(Color.white)
            .cornerRadius(20)
            .shadow(color: Color.black.opacity(0.05), radius: 15, x: 0, y: 5)
    }
    
    // 玻璃拟态风格：磨砂玻璃背景
    func glassMorphismStyle() -> some View {
        self.background(.ultraThinMaterial)
            .cornerRadius(20)
            .shadow(color: Color.black.opacity(0.1), radius: 10, x: 0, y: 5)
    }
}

// MARK: - Location Manager (定位服务)
// 负责获取用户当前位置、权限处理、以及将坐标转换为文字地址
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var locationName: String = ""
    @Published var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 22.1987, longitude: 113.5439), // 默认澳门位置
        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
    )
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }
    
    func requestPermission() { manager.requestWhenInUseAuthorization() }
    
    func requestLocation() {
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        DispatchQueue.main.async {
            withAnimation(.easeInOut) {
                self.region = MKCoordinateRegion(
                    center: location.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                )
            }
        }
        // 反向地理编码：将坐标转为街道名称
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { placemarks, error in
            if let place = placemarks?.first {
                let name = place.name ?? place.thoroughfare ?? place.locality ?? "我的位置"
                DispatchQueue.main.async { self.locationName = name }
            }
        }
        manager.stopUpdatingLocation()
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("定位失败: \(error.localizedDescription)")
    }
}

// MARK: - Main Entry View (App 入口)
struct ContentView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var rideService: RideService
    
    var body: some View {
        if authManager.isLoggedIn {
            MainTabView()
                .onAppear { rideService.subscribeToRides() } // 进入主页时连接数据库监听
                .transition(.opacity)
        } else {
            LoginView()
                .transition(.move(edge: .bottom))
        }
    }
}

// MARK: - Login / Register View (登录/注册页 - 深度美化版)
struct LoginView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var name = ""
    @State private var phone = ""
    @State private var selectedCountryCode = "+853"
    @State private var selectedRole: UserRole = .carpooler
    @State private var carPlate = ""
    @State private var insuranceExpiry = Date().addingTimeInterval(60 * 60 * 24 * 180)
    
    @State private var showingRegister = false
    @State private var isPasswordVisible = false
    @State private var isConfirmPasswordVisible = false
    @State private var validationErrors: [String] = []
    
    // 错误状态
    @State private var emailError: String?
    @State private var passwordError: String?
    @State private var phoneError: String?
    @State private var carPlateError: String?
    @State private var insuranceError: String?
    
    @EnvironmentObject var authManager: AuthManager
    let countryCodes = CountryCode.supportedCodes
    
    var body: some View {
        ZStack {
            // 背景：动态弥散光感
            LinearGradient(colors: [Color.cookiePrimary.opacity(0.3), Color.blue.opacity(0.1), Color.white], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            
            // 装饰性圆球
            Circle()
                .fill(Color.cookiePrimary.opacity(0.2))
                .frame(width: 200, height: 200)
                .offset(x: -100, y: -300)
                .blur(radius: 20)
            
            ScrollView(showsIndicators: false) {
                VStack(spacing: 30) {
                    // Logo 区域
                    VStack(spacing: 10) {
                        Image(systemName: "car.side.air.fresh")
                            .font(.system(size: 70))
                            .foregroundStyle(
                                LinearGradient(colors: [.cookiePrimary, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                            .padding()
                            .background(
                                Circle()
                                    .fill(.white)
                                    .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
                            )
                        
                        Text(showingRegister ? "加入我们" : "欢迎回来")
                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                            .foregroundColor(.cookieText)
                        
                        Text("开启您的校园拼车之旅")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                    .padding(.top, 60)
                    
                    // 表单卡片
                    VStack(spacing: 20) {
                        // 身份切换 (仅注册)
                        if showingRegister {
                            HStack {
                                RoleButton(title: "乘客", icon: "figure.walk", isSelected: selectedRole == .carpooler) { selectedRole = .carpooler }
                                RoleButton(title: "车主", icon: "car.fill", isSelected: selectedRole == .carOwner) { selectedRole = .carOwner }
                            }
                            .padding(.bottom, 10)
                            
                            ModernInput(icon: "person.fill", placeholder: "昵称", text: $name)
                        }
                        
                        ModernInput(icon: "envelope.fill", placeholder: showingRegister && selectedRole == .carpooler ? "Email (@must.edu.mo)" : "Email", text: $email)
                            .onChange(of: email) { _ in validateEmailField() }
                        if let err = emailError { ErrorText(text: err) }
                        
                        ModernPasswordInput(placeholder: "密码", text: $password, isVisible: $isPasswordVisible)
                            .onChange(of: password) { _ in if showingRegister { validatePasswordField() } }
                        if let err = passwordError { ErrorText(text: err) }
                        
                        if showingRegister {
                            ModernPasswordInput(placeholder: "确认密码", text: $confirmPassword, isVisible: $isConfirmPasswordVisible)
                            
                            HStack(spacing: 12) {
                                Menu {
                                    ForEach(countryCodes) { code in
                                        Button("\(code.flag) \(code.code)") { selectedCountryCode = code.code }
                                    }
                                } label: {
                                    Text(selectedCountryCode)
                                        .fontWeight(.bold)
                                        .foregroundColor(.primary)
                                        .padding()
                                        .background(Color.gray.opacity(0.1))
                                        .cornerRadius(12)
                                }
                                
                                ModernInput(icon: "phone.fill", placeholder: "手机号码", text: $phone)
                                    .keyboardType(.numberPad)
                            }
                            if let err = phoneError { ErrorText(text: err) }
                            
                            if selectedRole == .carOwner {
                                Divider().padding(.vertical)
                                Text("车辆认证").font(.headline).foregroundColor(.gray).frame(maxWidth: .infinity, alignment: .leading)
                                
                                ModernInput(icon: "text.viewfinder", placeholder: "车牌号 (如: M-12-34)", text: $carPlate)
                                    .onChange(of: carPlate) { _ in validateCarPlateField() }
                                if let err = carPlateError { ErrorText(text: err) }
                                
                                DatePicker("保险到期", selection: $insuranceExpiry, displayedComponents: .date)
                                    .padding()
                                    .background(Color.gray.opacity(0.05))
                                    .cornerRadius(12)
                            }
                        }
                        
                        // 错误汇总
                        if !validationErrors.isEmpty {
                            VStack(alignment: .leading) {
                                ForEach(validationErrors, id: \.self) { ErrorText(text: $0) }
                            }
                            .padding()
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(10)
                        }
                        
                        if let authError = authManager.authError {
                            Text(authError).font(.caption).foregroundColor(.red).padding()
                        }
                        
                        // 登录/注册按钮
                        Button(action: handleAction) {
                            Text(showingRegister ? "立即注册" : "登录")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(
                                    LinearGradient(colors: [.cookiePrimary, .purple.opacity(0.8)], startPoint: .leading, endPoint: .trailing)
                                )
                                .cornerRadius(16)
                                .shadow(color: .cookiePrimary.opacity(0.4), radius: 10, x: 0, y: 5)
                        }
                        .disabled(showingRegister && !isFormValid())
                        .opacity(showingRegister && !isFormValid() ? 0.6 : 1)
                        
                        // 切换模式
                        Button {
                            withAnimation(.spring()) {
                                showingRegister.toggle()
                                clearAllFields()
                                clearValidationErrors()
                            }
                        } label: {
                            Text(showingRegister ? "已有账号？去登录" : "没有账号？去注册")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(25)
                    .background(.ultraThinMaterial) // 玻璃效果
                    .cornerRadius(30)
                    .shadow(color: .black.opacity(0.05), radius: 20, x: 0, y: 10)
                    .padding(.horizontal)
                }
                .padding(.bottom, 50)
            }
        }
    }
    
    // MARK: - Validation Logic (验证逻辑)
    func validateEmailField() {
        if email.isEmpty { emailError = nil; return }
        if showingRegister && selectedRole == .carpooler {
            if !ValidationUtilities.validateCarpoolerEmail(email) { emailError = "邮箱必须以 @must.edu.mo 结尾" } else { emailError = nil }
        } else { emailError = nil }
    }
    func validatePasswordField() {
        if password.isEmpty { passwordError = nil; return }
        passwordError = ValidationUtilities.getPasswordStrengthError(password)
    }
    func validatePasswordMatch() {}
    func validatePhoneField() {
        if phone.isEmpty { phoneError = nil; return }
        phoneError = ValidationUtilities.getPhoneValidationError(countryCode: selectedCountryCode, phoneNumber: phone)
    }
    func validateCarPlateField() {
        if carPlate.isEmpty { carPlateError = nil; return }
        carPlateError = ValidationUtilities.getCarPlateError(carPlate)
    }
    func validateInsuranceField() { insuranceError = ValidationUtilities.getInsuranceExpiryError(insuranceExpiry) }
    func isFormValid() -> Bool {
        if !showingRegister { return !email.isEmpty && !password.isEmpty }
        let errors = ValidationUtilities.validateRegistrationForm(role: selectedRole, name: name, email: email, password: password, confirmPassword: confirmPassword, countryCode: selectedCountryCode, phone: phone, carPlate: selectedRole == .carOwner ? carPlate : nil, insuranceExpiry: selectedRole == .carOwner ? insuranceExpiry : nil)
        return errors.isEmpty
    }
    func clearValidationErrors() { validationErrors = []; emailError = nil; passwordError = nil; phoneError = nil; carPlateError = nil; insuranceError = nil }
    func clearAllFields() { email = ""; password = ""; confirmPassword = ""; name = ""; phone = ""; carPlate = ""; insuranceExpiry = Date().addingTimeInterval(60 * 60 * 24 * 180); selectedCountryCode = "+853"; selectedRole = .carpooler; isPasswordVisible = false; isConfirmPasswordVisible = false }
    func handleAction() {
        clearValidationErrors()
        if showingRegister {
            let errors = ValidationUtilities.validateRegistrationForm(role: selectedRole, name: name, email: email, password: password, confirmPassword: confirmPassword, countryCode: selectedCountryCode, phone: phone, carPlate: selectedRole == .carOwner ? carPlate : nil, insuranceExpiry: selectedRole == .carOwner ? insuranceExpiry : nil)
            if !errors.isEmpty { validationErrors = errors; return }
            authManager.register(name: name, email: email, password: password, phone: selectedCountryCode + phone, role: selectedRole, carPlate: selectedRole == .carOwner ? carPlate : nil, insuranceExpiry: selectedRole == .carOwner ? insuranceExpiry : nil)
        } else {
            if email.isEmpty || password.isEmpty { validationErrors = ["请输入邮箱和密码"]; return }
            authManager.login(email: email, password: password)
        }
    }
}

// MARK: - UI Components (通用 UI 组件)
struct ModernInput: View {
    var icon: String
    var placeholder: String
    @Binding var text: String
    
    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: icon)
                .foregroundColor(.gray)
                .frame(width: 20)
            TextField(placeholder, text: $text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
        .padding()
        .background(Color.white) // 纯白背景
        .cornerRadius(15)
        .shadow(color: .black.opacity(0.03), radius: 5, x: 0, y: 2)
    }
}

struct ModernPasswordInput: View {
    var placeholder: String
    @Binding var text: String
    @Binding var isVisible: Bool
    
    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: "lock.fill")
                .foregroundColor(.gray)
                .frame(width: 20)
            
            if isVisible {
                TextField(placeholder, text: $text)
            } else {
                SecureField(placeholder, text: $text)
            }
            
            Button(action: { isVisible.toggle() }) {
                Image(systemName: isVisible ? "eye.slash" : "eye")
                    .foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(15)
        .shadow(color: .black.opacity(0.03), radius: 5, x: 0, y: 2)
    }
}

struct RoleButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack {
                Image(systemName: icon)
                    .font(.title2)
                Text(title).font(.caption).fontWeight(.bold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? Color.cookiePrimary : Color.white)
            .foregroundColor(isSelected ? .white : .gray)
            .cornerRadius(12)
            .shadow(color: isSelected ? Color.cookiePrimary.opacity(0.3) : .clear, radius: 8, x: 0, y: 4)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.clear : Color.gray.opacity(0.2), lineWidth: 1)
            )
        }
    }
}

struct ErrorText: View {
    let text: String
    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(text)
        }
        .font(.caption)
        .foregroundColor(.red)
    }
}

// MARK: - 主 Tab 视图
struct MainTabView: View {
    init() {
        // 自定义 TabBar 外观，使其更具通透感
        let appearance = UITabBarAppearance()
        appearance.backgroundEffect = UIBlurEffect(style: .systemChromeMaterial)
        appearance.backgroundColor = UIColor.white.withAlphaComponent(0.5)
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
    
    var body: some View {
        TabView {
            SimpleHomeView()
                .tabItem { Label("大厅", systemImage: "safari.fill") }
            
            AdvancedSearchView()
                .tabItem { Label("探索", systemImage: "magnifyingglass.circle.fill") }
            
            SimplePublishView()
                .tabItem { Label("发布", systemImage: "plus.circle.fill") }
            
            ProfileView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
        }
        .tint(.cookiePrimary) // 主题色
    }
}

// MARK: - 首页 (拼车大厅 - 带地图背景)
struct SimpleHomeView: View {
    @EnvironmentObject var rideService: RideService
    @StateObject private var locationManager = LocationManager()
    
    @State private var searchStart: String = ""
    @State private var searchEnd: String = ""

    var filteredRides: [Ride] {
        if searchStart.isEmpty && searchEnd.isEmpty { return rideService.rides }
        return rideService.rides.filter { ride in
            (searchStart.isEmpty || ride.startLocation.localizedCaseInsensitiveContains(searchStart)) &&
            (searchEnd.isEmpty || ride.endLocation.localizedCaseInsensitiveContains(searchEnd))
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Color.cookieBackground.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // 顶部地图展示区 (大厅背景)
                    ZStack(alignment: .bottom) {
                        AppleMapView(mode: .display, region: $locationManager.region, selectedLocationName: .constant(""))
                            .frame(height: 220)
                            .mask(LinearGradient(gradient: Gradient(stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: 0.8),
                                .init(color: .clear, location: 1)
                            ]), startPoint: .top, endPoint: .bottom))
                            .ignoresSafeArea(edges: .top)
                        
                        // 悬浮搜索栏
                        HStack(spacing: 12) {
                            HStack {
                                Image(systemName: "mappin.and.ellipse").foregroundColor(.cookiePrimary)
                                TextField("出发地", text: $searchStart)
                            }
                            .padding(12)
                            .background(Color.white)
                            .cornerRadius(12)
                            
                            Image(systemName: "arrow.right").foregroundColor(.gray)
                            
                            HStack {
                                Image(systemName: "flag.fill").foregroundColor(.blue)
                                TextField("目的地", text: $searchEnd)
                            }
                            .padding(12)
                            .background(Color.white)
                            .cornerRadius(12)
                        }
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(20)
                        .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
                        .padding(.horizontal)
                        .offset(y: 30) // 悬浮一半在地图上
                    }
                    .zIndex(1)
                    
                    // 列表内容
                    if filteredRides.isEmpty {
                        Spacer()
                        ContentUnavailableView("暂无行程", systemImage: "car.side.air.fresh", description: Text("试试发布一个新行程吧"))
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 16) {
                                Color.clear.frame(height: 20) // 给悬浮搜索栏留位置
                                ForEach(filteredRides) { ride in
                                    NavigationLink(destination: RideDetailView(ride: ride)) {
                                        RideCard(ride: ride)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                            .padding()
                        }
                    }
                }
            }
            .navigationTitle("拼车大厅")
            .navigationBarHidden(true)
            .onAppear { locationManager.requestPermission() }
        }
    }
}

// MARK: - RideCard (全新设计：时间轴风格)
struct RideCard: View {
    let ride: Ride
    
    var body: some View {
        VStack(spacing: 0) {
            // 顶部：司机信息与价格
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 40, height: 40)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.gray))
                    
                    VStack(alignment: .leading) {
                        Text(ride.ownerName).font(.subheadline).fontWeight(.bold)
                        Text(ride.formattedDate).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
                Text("¥\(ride.pricePerSeat)")
                    .font(.title3)
                    .fontWeight(.heavy)
                    .foregroundColor(.cookiePrimary)
            }
            .padding()
            .background(Color.gray.opacity(0.03))
            
            Divider()
            
            // 中部：路线时间轴
            HStack(alignment: .center, spacing: 15) {
                // 时间轴线条
                VStack(spacing: 0) {
                    Circle().fill(Color.green).frame(width: 8, height: 8)
                    Rectangle().fill(Color.gray.opacity(0.3)).frame(width: 2, height: 30)
                    Circle().fill(Color.red).frame(width: 8, height: 8)
                }
                .padding(.vertical, 4)
                
                VStack(alignment: .leading, spacing: 20) {
                    Text(ride.startLocation).font(.body).fontWeight(.medium)
                    Text(ride.endLocation).font(.body).fontWeight(.medium)
                }
                Spacer()
                
                // 座位信息
                VStack {
                    Image(systemName: "car.circle.fill")
                        .font(.largeTitle)
                        .foregroundColor(ride.availableSeats > 0 ? .blue : .gray)
                    Text("余 \(ride.availableSeats) 座")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(ride.availableSeats > 0 ? .blue : .gray)
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 4)
    }
}

// MARK: - 发布行程 (沉浸式地图选择)
struct SimplePublishView: View {
    @EnvironmentObject var rideService: RideService
    @EnvironmentObject var authManager: AuthManager
    @StateObject private var locationManager = LocationManager()
    
    @State private var startLocation: String = ""
    @State private var endLocation: String = ""
    @State private var departureDate: Date = Date().addingTimeInterval(3600)
    @State private var availableSeats: Int = 1
    @State private var pricePerSeat: Int = 20
    @State private var notes: String = ""
    @State private var isShowingSuccessMessage = false
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                // 全屏地图作为背景
                AppleMapView(mode: .selection, region: $locationManager.region, selectedLocationName: $startLocation)
                    .ignoresSafeArea()
                
                // 顶部遮罩（用于显示标题）
                VStack {
                    Rectangle()
                        .fill(LinearGradient(colors: [.white.opacity(0.9), .clear], startPoint: .top, endPoint: .bottom))
                        .frame(height: 100)
                        .ignoresSafeArea()
                    Spacer()
                }
                .allowsHitTesting(false)
                
                // 底部浮动面板
                ScrollView {
                    VStack(spacing: 20) {
                        Capsule().fill(Color.gray.opacity(0.3)).frame(width: 40, height: 5).padding(.top, 10)
                        
                        Text("发布新行程").font(.title2).fontWeight(.bold)
                        
                        VStack(alignment: .leading, spacing: 15) {
                            Text("路线信息").font(.caption).foregroundColor(.gray)
                            ModernInput(icon: "mappin.and.ellipse", placeholder: "出发地 (拖动地图自动填入)", text: $startLocation)
                            ModernInput(icon: "flag.fill", placeholder: "目的地", text: $endLocation)
                            
                            Divider()
                            
                            Text("出行详情").font(.caption).foregroundColor(.gray)
                            DatePicker("出发时间", selection: $departureDate, in: Date()...)
                                .padding().background(Color.gray.opacity(0.05)).cornerRadius(12)
                            
                            HStack {
                                Text("空余座位")
                                Spacer()
                                Stepper("\(availableSeats)", value: $availableSeats, in: 1...6)
                            }.padding().background(Color.gray.opacity(0.05)).cornerRadius(12)
                            
                            HStack {
                                Text("单人价格")
                                Spacer()
                                Stepper("¥ \(pricePerSeat)", value: $pricePerSeat, in: 0...500, step: 5)
                            }.padding().background(Color.gray.opacity(0.05)).cornerRadius(12)
                            
                            ModernInput(icon: "note.text", placeholder: "备注 (选填)", text: $notes)
                        }
                        
                        Button(action: publishRide) {
                            Text("确认发布")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(LinearGradient(colors: [.cookiePrimary, .pink], startPoint: .leading, endPoint: .trailing))
                                .cornerRadius(16)
                                .shadow(color: .pink.opacity(0.4), radius: 8, x: 0, y: 4)
                        }
                        .disabled(startLocation.isEmpty || endLocation.isEmpty)
                        .opacity(startLocation.isEmpty || endLocation.isEmpty ? 0.6 : 1)
                        .padding(.bottom, 20)
                    }
                    .padding(.horizontal)
                    .background(
                        RoundedRectangle(cornerRadius: 30)
                            .fill(.ultraThinMaterial)
                            .shadow(radius: 10)
                    )
                }
                .frame(maxHeight: 500) // 限制高度，露出上半部分地图
            }
            .navigationTitle("发布")
            .navigationBarTitleDisplayMode(.inline)
            .alert("发布成功", isPresented: $isShowingSuccessMessage) { Button("OK") { resetForm() } }
            .onAppear { locationManager.requestPermission() }
        }
    }
    
    func publishRide() {
        guard let user = authManager.currentUser else { return }
        let newRide = Ride(ownerID: user.id ?? "", ownerName: user.name, ownerPhone: user.phone, startLocation: startLocation, endLocation: endLocation, departureTime: departureDate, availableSeats: availableSeats, pricePerSeat: pricePerSeat, notes: notes, status: "Active", passengerIDs: [])
        rideService.addRide(newRide)
        isShowingSuccessMessage = true
    }
    func resetForm() { startLocation = ""; endLocation = ""; notes = "" }
}

// MARK: - 智能搜索 (大标题风格 + 交互式地图)
struct AdvancedSearchView: View {
    @EnvironmentObject var rideService: RideService
    @EnvironmentObject var authManager: AuthManager
    @StateObject private var locationManager = LocationManager()
    
    @State private var selectedTime: Date = Date()
    @State private var originInput: String = ""
    @State private var destinationInput: String = ""
    @State private var navigateToResults = false
    @State private var searchResults: [Ride] = []
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 25) {
                    // 顶部地图 Hero View
                    ZStack(alignment: .bottomLeading) {
                        AppleMapView(mode: .selection, region: $locationManager.region, selectedLocationName: $originInput)
                            .frame(height: 250)
                            .cornerRadius(25)
                            .shadow(color: .black.opacity(0.1), radius: 10, y: 5)
                        
                        LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .bottom, endPoint: .top)
                            .frame(height: 80)
                            .cornerRadius(25)
                        
                        Text("拖动地图选择起点")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding()
                    }
                    .padding(.horizontal)
                    
                    // 搜索卡片
                    VStack(alignment: .leading, spacing: 20) {
                        Text("去哪里？")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        VStack(spacing: 15) {
                            ModernInput(icon: "mappin.and.ellipse", placeholder: "出发地", text: $originInput)
                            ModernInput(icon: "flag.fill", placeholder: "目的地", text: $destinationInput)
                            
                            HStack {
                                Image(systemName: "clock.fill").foregroundColor(.cookiePrimary)
                                DatePicker("出发时间", selection: $selectedTime, displayedComponents: [.date, .hourAndMinute])
                            }
                            .padding()
                            .background(Color.white)
                            .cornerRadius(15)
                            .shadow(color: .black.opacity(0.03), radius: 5, y: 2)
                        }
                        
                        Button(action: performSearch) {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                Text("开始搜索")
                            }
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.cookiePrimary)
                            .cornerRadius(16)
                            .shadow(color: .cookiePrimary.opacity(0.4), radius: 8, x: 0, y: 4)
                        }
                    }
                    .padding(25)
                    .background(Color.white)
                    .cornerRadius(25)
                    .shadow(color: .black.opacity(0.05), radius: 15, y: 5)
                    .padding(.horizontal)
                }
                .padding(.top)
            }
            .background(Color.cookieBackground.ignoresSafeArea())
            .navigationTitle("智能搜索")
            .navigationDestination(isPresented: $navigateToResults) {
                AdvancedSearchResultsView(searchResults: searchResults)
            }
            .onAppear { locationManager.requestPermission() }
        }
    }
    
    // ... (search logic same as before)
    private func performSearch() {
        var results = rideService.rides
        if !originInput.isEmpty { results = results.filter { $0.startLocation.localizedCaseInsensitiveContains(originInput) } }
        if !destinationInput.isEmpty { results = results.filter { $0.endLocation.localizedCaseInsensitiveContains(destinationInput) } }
        let searchTimeStart = selectedTime.addingTimeInterval(-3600)
        results = results.filter { $0.departureTime >= searchTimeStart }
        let now = Date().addingTimeInterval(-1800)
        results = results.filter { $0.departureTime > now }
        searchResults = results.sorted { $0.departureTime < $1.departureTime }
        navigateToResults = true
    }
}

// MARK: - 搜索结果 (保持逻辑，优化 UI)
struct AdvancedSearchResultsView: View {
    @EnvironmentObject var rideService: RideService
    @Environment(\.dismiss) private var dismiss
    let searchResults: [Ride]
    
    var body: some View {
        ZStack {
            Color.cookieBackground.ignoresSafeArea()
            if searchResults.isEmpty {
                ContentUnavailableView("无结果", systemImage: "magnifyingglass", description: Text("换个时间或地点试试"))
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(searchResults) { ride in
                            NavigationLink(destination: RideDetailView(ride: ride)) {
                                RideCard(ride: ride) // 复用优化后的 RideCard
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("搜索结果")
    }
}

// MARK: - 详情页 (复用 RideDetailView，使用 Route 模式)
struct RideDetailView: View {
    let ride: Ride
    @EnvironmentObject var rideService: RideService
    @EnvironmentObject var authManager: AuthManager
    @Environment(\.dismiss) var dismiss
    
    @State private var showJoinAlert = false
    @State private var showSuccessAlert = false
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    
    var isOwner: Bool { ride.ownerID == authManager.currentUser?.id }
    var isBooked: Bool { guard let uid = authManager.currentUser?.id else { return false }; return ride.passengerIDs.contains(uid) }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // 顶部大地图 (Route 模式)
                AppleMapView(mode: .route(start: ride.startLocation, end: ride.endLocation), region: .constant(MKCoordinateRegion()), selectedLocationName: .constant(""))
                    .frame(height: 300)
                    .ignoresSafeArea(edges: .top)
                
                // 内容详情卡片
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(ride.startLocation).font(.title2).fontWeight(.bold)
                            Image(systemName: "arrow.down").foregroundColor(.gray).padding(.leading, 5)
                            Text(ride.endLocation).font(.title2).fontWeight(.bold)
                        }
                        Spacer()
                        VStack {
                            Text("¥\(ride.pricePerSeat)").font(.largeTitle).fontWeight(.heavy).foregroundColor(.cookiePrimary)
                            Text("每人").font(.caption).foregroundColor(.gray)
                        }
                    }
                    
                    Divider()
                    
                    HStack(spacing: 20) {
                        InfoBadge(icon: "calendar", title: "出发时间", value: ride.formattedDate)
                        InfoBadge(icon: "person.2.fill", title: "剩余座位", value: "\(ride.availableSeats)")
                    }
                    
                    Text("备注").font(.headline)
                    Text(ride.notes.isEmpty ? "无备注" : ride.notes).font(.body).foregroundColor(.secondary).padding().background(Color.gray.opacity(0.05)).cornerRadius(10)
                    
                    Spacer().frame(height: 20)
                    
                    // 按钮组
                    if isOwner {
                        Button(action: {
                            rideService.deleteRide(ride)
                            dismiss()
                        }) {
                            Text("删除行程")
                                .font(.headline).foregroundColor(.white).frame(maxWidth: .infinity).padding()
                                .background(Color.red).cornerRadius(16)
                        }
                    } else {
                        Button(action: { isBooked ? cancelBooking() : (showJoinAlert = true) }) {
                            Text(isBooked ? "取消预订" : (ride.availableSeats > 0 ? "立即加入" : "已满座"))
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(isBooked ? Color.orange : (ride.availableSeats > 0 ? Color.cookiePrimary : Color.gray))
                                .cornerRadius(16)
                                .shadow(radius: 5)
                        }
                        .disabled(!isBooked && ride.availableSeats <= 0)
                    }
                }
                .padding(25)
                .background(Color.white)
                .cornerRadius(30)
                .offset(y: -30) // 上移覆盖地图底部
            }
        }
        .edgesIgnoringSafeArea(.top)
        .alert("确认", isPresented: $showJoinAlert) { Button("取消", role: .cancel){}; Button("加入", role: .destructive){ joinRide() } } message: { Text("确定要加入此行程吗？") }
        .alert("成功", isPresented: $showSuccessAlert) { Button("OK"){ dismiss() } } message: { Text("加入成功！") }
        .alert("失败", isPresented: $showErrorAlert) { Button("OK"){} } message: { Text(errorMessage) }
    }
    
    // Helper Views
    func InfoBadge(icon: String, title: String, value: String) -> some View {
        VStack(alignment: .leading) {
            HStack { Image(systemName: icon).foregroundColor(.cookiePrimary); Text(title).font(.caption).foregroundColor(.gray) }
            Text(value).font(.headline).fontWeight(.bold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.cookieBackground)
        .cornerRadius(12)
    }
    
    // Logic
    func joinRide() {
        guard let uid = authManager.currentUser?.id else { errorMessage = "请先登录"; showErrorAlert = true; return }
        if ride.passengerIDs.contains(uid) { errorMessage = "已加入过"; showErrorAlert = true; return }
        rideService.bookRide(ride: ride, userID: uid)
        showSuccessAlert = true
    }
    func cancelBooking() {
        guard let uid = authManager.currentUser?.id else { return }
        rideService.cancelBooking(ride: ride, userID: uid)
        dismiss()
    }
}

// MARK: - 兼容旧版调用的详情页 (为了 ProfileView 能正常工作)
// ProfileView 需要引用 MyPublishedRidesView 和 MyBookedRidesView
struct MyPublishedRidesView: View {
    let userID: String
    @EnvironmentObject var rideService: RideService
    var myRides: [Ride] { rideService.rides.filter { $0.ownerID == userID } }
    var body: some View {
        List(myRides) { ride in
            NavigationLink(destination: RideDetailView(ride: ride)) { RideCard(ride: ride) }
        }.navigationTitle("我的发布")
    }
}

struct MyBookedRidesView: View {
    let userID: String
    @EnvironmentObject var rideService: RideService
    var bookedRides: [Ride] { rideService.rides.filter { $0.passengerIDs.contains(userID) } }
    var body: some View {
        List(bookedRides) { ride in
            NavigationLink(destination: RideDetailView(ride: ride)) { RideCard(ride: ride) }
        }.navigationTitle("我的预订")
    }
}

// 保留 AdvancedRideDetailView 和 AdvancedRideCard 以防万一，但逻辑已合并
struct AdvancedRideDetailView: View {
    let ride: Ride
    var body: some View { RideDetailView(ride: ride) }
}
struct AdvancedRideCard: View {
    let ride: Ride
    var body: some View { RideCard(ride: ride) }
}
