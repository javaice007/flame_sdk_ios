//
//  SwiftCompatibilityTests.swift
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S1: verifies Swift hosts can import the module, see the new
//  public types and call the new class methods.
//

import XCTest
import flame_sdk_ios

final class SwiftCompatibilityTests: XCTestCase {

    func testNewPublicTypesAreVisibleFromSwift() {
        // 值对象可构造
        let slots = FlameNativeAdRenderSlots()
        XCTAssertNil(slots.containerView)

        // 枚举可用
        let t = FlameNativeAdInteractionType.openURL
        XCTAssertEqual(t.rawValue, 2)

        // 能力查询在测试环境（未初始化）返回 false
        XCTAssertFalse(FlameSdk.isSelfRenderNativeSupported())

        // 工厂在未初始化下返回 nil（Swift 侧可空语义正确）
        let listener = SwiftDummyListener()
        let ad: FlameSelfRenderNativeAd? = FlameSdk.createSelfRenderNativeAd(
            with: UIViewController(),
            placementId: "flame-native-test",
            listener: listener)
        XCTAssertNil(ad)
    }
}

/// 仅实现 required 方法的宿主 Listener（验证 @optional 兼容）
final class SwiftDummyListener: NSObject, FlameNativeListener {
    func onAdLoaded() {}
    func onAdError(_ code: String, desc: String) {}
    func onAdShow() {}
    func onAdClicked() {}
    func onAdClosed() {}
}
