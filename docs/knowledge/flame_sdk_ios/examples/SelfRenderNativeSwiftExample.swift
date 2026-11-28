// IOS-NATIVE-S3 客户接入示例（Swift + SwiftUI 桥接 + 动态高度 + 页面级管理器）
// 类型检查（S5-P21，对最终候选 XCFramework 实测）：
// DEVELOPER_DIR=<Xcode> xcrun swiftc -typecheck -sdk <iphoneos SDK> -target arm64-apple-ios13.0 -F <xcframework 所在目录> SelfRenderNativeSwiftExample.swift
import SwiftUI
import flame_sdk_ios

// MARK: - 自足回调包装（客户侧内联定义即可；FlameNativeListener 全部回调 @optional）

final class SelfRenderNativeListener: NSObject, FlameNativeListener {
    var handleAdLoaded: (() -> Void)?
    var handleAdError: ((String, String) -> Void)?
    var handleAdShow: (() -> Void)?
    var handleAdClicked: (() -> Void)?
    var handleAdClosed: (() -> Void)?
    var handleAdMaterialReady: ((FlameNativeAdMaterial) -> Void)?
    var handleAdRenderSuccess: (() -> Void)?
    var handleAdRenderFailed: ((String, String) -> Void)?
    var handleAdRevenue: ((FlameAdRevenueInfo) -> Void)?
    var handleAdVideoStart: (() -> Void)?
    var handleAdVideoEnd: (() -> Void)?
    var handleAdDetailClosed: (() -> Void)?

    func onAdLoaded() { handleAdLoaded?() }
    func onAdError(_ code: String, desc: String) { handleAdError?(code, desc) }
    func onAdShow() { handleAdShow?() }
    func onAdClicked() { handleAdClicked?() }
    func onAdClosed() { handleAdClosed?() }
    func onAdMaterialReady(_ material: FlameNativeAdMaterial!) { handleAdMaterialReady?(material) }
    func onAdRenderSuccess() { handleAdRenderSuccess?() }
    func onAdRenderFailed(_ code: String!, desc: String!) { handleAdRenderFailed?(code, desc) }
    func onAdRevenue(_ revenue: FlameAdRevenueInfo!) { handleAdRevenue?(revenue) }
    func onAdVideoStart() { handleAdVideoStart?() }
    func onAdVideoEnd() { handleAdVideoEnd?() }
    func onAdDetailClosed() { handleAdDetailClosed?() }
}

// MARK: - 页面级广告管理器（每次进入页面新建会话，退出销毁）

final class SelfRenderAdSession: ObservableObject {
    @Published var adHeight: CGFloat = 0          // UIKit 实际高度 → SwiftUI 动态高度
    @Published var phase: String = "未加载"
    private var ad: (any FlameSelfRenderNativeAd)?
    private let listener = SelfRenderNativeListener()

    func load(viewController: UIViewController) {
        ad?.destroy()
        ad = nil
        guard let created = FlameSdk.createSelfRenderNativeAd(
            with: viewController,
            placementId: "<flame-native-placement-id>",
            listener: listener) else { return }
        ad = created

        listener.handleAdLoaded = { [weak self] in
            self?.ad?.prepareMaterial()          // 原子消费一条 Offer
        }
        listener.handleAdMaterialReady = { [weak self] (material: FlameNativeAdMaterial) in
            self?.phase = "素材就绪（绑定时由宿主填充）"
            self?.bindRequestIfNeeded()
        }
        listener.handleAdRenderSuccess = { [weak self] in
            self?.phase = "渲染提交成功（≠曝光）"
        }
        listener.handleAdShow = { [weak self] in
            self?.phase = "SDK 正式曝光"
        }
        listener.handleAdClosed = { [weak self] in
            self?.phase = "已关闭"
            self?.ad = nil                        // 宿主据 onAdClosed 移除卡片
        }
        listener.handleAdRevenue = { (revenue: FlameAdRevenueInfo) in
            _ = revenue.revenue                   // NSDecimalNumber（publisher_revenue 原值）
            _ = revenue.currency
            _ = revenue.precision
            _ = revenue.impressionId
        }
        listener.handleAdError = { [weak self] (code: String, desc: String) in
            self?.phase = "错误 \(code)"
        }

        ad?.load(withUserId: "", userCustomData: "", width: UIScreen.main.bounds.width - 24, height: 0)
    }

    /// 由宿主卡片（UIViewRepresentable）在 UI 就绪后回调
    func bindRequestIfNeeded() {}

    func bind(adRoot: UIView, container: UIView, mediaSlot: UIView,
              title: UILabel, desc: UILabel, cta: UILabel,
              icon: UIImageView, close: UIButton, adMark: UILabel) {
        guard let ad = ad, ad.material != nil else { return }
        let slots = FlameNativeAdRenderSlots()
        slots.containerView = container
        slots.adRootView = adRoot
        slots.mediaSlotView = mediaSlot
        slots.titleLabel = title
        slots.descLabel = desc
        slots.ctaLabel = cta
        slots.iconImageView = icon
        slots.dislikeButton = close            // 统一关闭组件（合规必填）
        slots.adMarkSlotView = adMark
        slots.clickableViews = [title, desc, cta]
        ad.bindMaterial(with: slots)
    }

    /// 退出页面：销毁全部
    func destroy() {
        ad?.destroy()
        ad = nil
    }
}

// MARK: - SwiftUI 桥接（UIKit 卡片 + 内在高度回传）

struct SelfRenderAdCard: UIViewRepresentable {
    let session: SelfRenderAdSession
    let onHeight: (CGFloat) -> Void

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .secondarySystemBackground
        // 宿主卡片 UI 构建 + 素材就绪后 session.bind(adRoot:container:...)
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

// MARK: - 页面

@available(iOS 14.0, *)
struct SelfRenderPage: View {
    @StateObject private var session = SelfRenderAdSession()
    @State private var height: CGFloat = 120

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("状态：\(session.phase)")
                SelfRenderAdCard(session: session) { height = $0 }
                    .frame(height: max(height, 120))
            }
            .padding(12)
        }
        .navigationTitle("原生自渲染")
        .onAppear {
            let keyWindow = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first?.windows.first(where: { $0.isKeyWindow })
            if let vc = keyWindow?.rootViewController {
                session.load(viewController: vc)
            }
        }
        .onDisappear { session.destroy() }
    }
}
