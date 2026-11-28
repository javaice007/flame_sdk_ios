// IOS-NATIVE-S3 客户接入示例（Swift + SwiftUI 桥接 + 动态高度 + 页面级管理器）
// 类型检查：swiftc -typecheck -F <framework 目录> SelfRenderNativeSwiftExample.swift
import SwiftUI
import flame_sdk_ios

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

        listener.onAdLoaded = { [weak self] in
            self?.ad?.prepareMaterial()          // 原子消费一条 Offer
        }
        listener.onAdMaterialReady = { [weak self] _ in
            self?.phase = "素材就绪（绑定时由宿主填充）"
            self?.bindRequestIfNeeded()
        }
        listener.onAdRenderSuccess = { [weak self] in
            self?.phase = "渲染提交成功（≠曝光）"
        }
        listener.onAdShow = { [weak self] in
            self?.phase = "SDK 正式曝光"
        }
        listener.onAdClosed = { [weak self] in
            self?.phase = "已关闭"
            self?.ad = nil                        // 宿主据 onAdClosed 移除卡片
        }
        listener.onAdRevenue = { revenue in
            _ = revenue.revenue                   // NSDecimalNumber（publisher_revenue 原值）
            _ = revenue.currency
            _ = revenue.precision
            _ = revenue.impressionId
        }
        listener.onAdError = { code, desc in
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
            if let vc = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController })
                .first {
                session.load(viewController: vc)
            }
        }
        .onDisappear { session.destroy() }
    }
}
