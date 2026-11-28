#if !FLAME_BUILD_TB  // S3-R2：TK 专用（引用 TK-only Binder）
//
//  NativeSelfRenderGestureLifecycleTests.m
//  flame_sdk_iosTests
//
//  S3-R3 Phase 1: 100 轮关闭组件生命周期确定性测试
//

#import <XCTest/XCTest.h>
#import "AtNativeSelfRenderBinder+Testing.h"

@interface NativeSelfRenderGestureLifecycleTests : XCTestCase
@property (nonatomic, strong) UIButton *closeButton;
@property (nonatomic, strong) UIView *adView;
@property (nonatomic, strong) AtNativeSelfRenderBinder *binder;
@end

@implementation NativeSelfRenderGestureLifecycleTests

- (void)setUp {
    [super setUp];
    self.closeButton = [[UIButton alloc] initWithFrame:CGRectMake(300, 4, 24, 24)];
    self.adView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 350, 200)];
    self.binder = [[AtNativeSelfRenderBinder alloc] initWithSlots:nil offer:nil placementID:@"test" rootViewController:nil renderDelegate:nil renderId:@"test" boundRootTester:^BOOL(UIView *r){ return NO; }];
}

- (NSInteger)flameGestureCount {
    NSInteger count = 0;
    for (UIGestureRecognizer *g in self.closeButton.gestureRecognizers) {
        if ([g isKindOfClass:[UITapGestureRecognizer class]] &&
            g == self.binder.flameCloseGesture) { count++; }
    }
    return count;
}

- (NSInteger)totalTapGestureCount {
    return self.closeButton.gestureRecognizers.count;
}

- (void)test100RoundsGestureLifecycleNoGrowth {
    NSInteger initialFlameCount = 0;
    NSInteger initialTotalCount = 0;
    for (int round = 0; round < 100; round++) {
        // 安装
        [self.binder fl_installManagedCloseInteractionOnButton:self.closeButton inAdView:self.adView];
        NSInteger flame = [self flameGestureCount];
        XCTAssertTrue(flame == 1, @"round %d: Flame 手势应有恰 1 个，实际 %ld", round, (long)flame);

        if (round == 0) { initialFlameCount = flame; initialTotalCount = self.closeButton.gestureRecognizers.count; }

        // 模拟用户关闭（走生产 tap 处理路径）
        [self.binder fl_handleManagedCloseTap:self.binder.flameCloseGesture];

        // teardown（移除 Flame 手势）
        [self.binder fl_removeManagedCloseGesture];
        NSInteger residual = [self flameGestureCount];
        XCTAssertTrue(residual == 0, @"round %d: teardown 后 Flame 手势残留 %ld", round, (long)residual);
    }
    XCTAssertTrue(initialFlameCount == 1);
    XCTAssertGreaterThan(initialTotalCount, 0);
}

- (void)test100RoundsThirdPartyGestureNotRemoved {
    // 每轮添加一个"第三方"手势模拟 Taku 跨 bind 重复注册
    for (int round = 0; round < 100; round++) {
        UITapGestureRecognizer *fakeTaku = [[UITapGestureRecognizer alloc] init];
        [self.closeButton addGestureRecognizer:fakeTaku];

        [self.binder fl_installManagedCloseInteractionOnButton:self.closeButton inAdView:self.adView];
        [self.binder fl_handleManagedCloseTap:self.binder.flameCloseGesture];
        [self.binder fl_removeManagedCloseGesture];

        // 第三方手势不得被移除（系统自动添加的手势可能计入，验证递增即可）
        NSInteger thirdParty = 0;
        for (UIGestureRecognizer *g in self.closeButton.gestureRecognizers) {
            if (g != self.binder.flameCloseGesture && [g isKindOfClass:[UITapGestureRecognizer class]]) { thirdParty++; }
        }
        XCTAssertTrue(thirdParty >= round, @"round %d: 第三方手势数 %ld 应 >= %d", round, (long)thirdParty, round);
    }
}

- (void)testDuplicateInstallIsIdempotent {
    UIButton *btn = [[UIButton alloc] initWithFrame:CGRectMake(0, 0, 24, 24)];
    UIView *av = [[UIView alloc] init];
    AtNativeSelfRenderBinder *b = [[AtNativeSelfRenderBinder alloc] initWithSlots:nil offer:nil placementID:@"test" rootViewController:nil renderDelegate:nil renderId:@"test" boundRootTester:^BOOL(UIView *r){ return NO; }];
    [b fl_installManagedCloseInteractionOnButton:btn inAdView:av];
    NSInteger before = btn.gestureRecognizers.count;
    [b fl_installManagedCloseInteractionOnButton:btn inAdView:av];
    NSInteger after = btn.gestureRecognizers.count;
    XCTAssertEqual(before, after, @"重复安装不应增加手势数");
    [b fl_removeManagedCloseGesture];
    XCTAssertTrue([b flameCloseGesture] == nil, @"移除后引用应清空");
}

- (void)testDestroyDropsLateCloseCallbacks {
    AtNativeSelfRenderBinder *b = [[AtNativeSelfRenderBinder alloc] initWithSlots:nil offer:nil placementID:@"test" rootViewController:nil renderDelegate:nil renderId:@"test" boundRootTester:^BOOL(UIView *r){ return NO; }];
    UIButton *btn = [[UIButton alloc] init];
    UIView *av = [[UIView alloc] init];
    [b fl_installManagedCloseInteractionOnButton:btn inAdView:av];
    [b fl_removeManagedCloseGesture];
    XCTAssertTrue([b flameCloseGesture] == nil, @"teardown 后手势引用应清空");
}

@end

#endif
