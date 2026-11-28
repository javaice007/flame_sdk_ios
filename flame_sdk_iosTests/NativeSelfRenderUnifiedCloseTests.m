//
//  NativeSelfRenderUnifiedCloseTests.m
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S2-R2-A-FIX：统一关闭机制
// （PLATFORM_CLOSE / FLAME_USER_CLOSE 单入口，onAdClosed 恰一次）
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

@interface NativeSelfRenderUnifiedCloseTests : XCTestCase
@property (nonatomic, strong) FakeSelfRenderAdapter *adapter;
@property (nonatomic, strong) FakeSelfRenderListener *listener;
@property (nonatomic, strong) UIViewController *viewController;
@property (nonatomic, strong) FlameNativeAdImpl *impl;
@property (nonatomic, strong) NSMutableArray<UIView *> *strongRefs;
@end

@implementation NativeSelfRenderUnifiedCloseTests

- (void)setUp {
    [super setUp];
    [[FlameSdk sharedInstance] setValue:@2 forKey:@"initState"];
    self.adapter = [[FakeSelfRenderAdapter alloc] init];
    self.listener = [[FakeSelfRenderListener alloc] init];
    self.viewController = [[UIViewController alloc] init];
    self.impl = [[FlameNativeAdImpl alloc] initWithViewController:self.viewController
                                                flamePlacementId:@"flame-native-test"
                                                     placementId:@"taku-native-test"
                                                        listener:self.listener
                                                         adapter:self.adapter];
    self.strongRefs = [NSMutableArray array];
}

- (void)tearDown {
    [self.impl destroy];
    self.impl = nil;
    [[FlameSdk sharedInstance] setValue:@0 forKey:@"initState"];
    [super tearDown];
}

- (void)enterMaterialReady {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
}

- (FlameNativeAdRenderSlots *)makeValidSlots {
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 200)];
    UIView *root = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 200)];
    UIButton *close = [[UIButton alloc] initWithFrame:CGRectMake(290, 4, 24, 24)];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(8, 8, 200, 20)];
    UIView *cta = [[UIView alloc] initWithFrame:CGRectMake(8, 160, 100, 30)];
    [root addSubview:title];
    [root addSubview:cta];
    [root addSubview:close];
    for (UIView *v in @[container, root, close, title, cta]) {
        [self.strongRefs addObject:v];
    }
    FlameNativeAdRenderSlots *slots = [[FlameNativeAdRenderSlots alloc] init];
    slots.containerView = container;
    slots.adRootView = root;
    slots.dislikeButton = close;
    slots.titleLabel = title;
    slots.clickableViews = @[ title, cta ];
    return slots;
}

#pragma mark - 两类关闭来源 → 统一 onAdClosed

- (void)testUserCloseDeliversOnAdClosedOnce {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);
    [self.adapter emitUserClose];
    XCTAssertEqual(self.listener.closedCount, 1, @"FLAME_USER_CLOSE 必须交付 onAdClosed 恰一次");
    XCTAssertEqual(self.listener.allEventsOnMainThread, YES);
}

- (void)testPlatformCloseDeliversOnAdClosedOnce {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);
    [self.adapter emitClose];
    XCTAssertEqual(self.listener.closedCount, 1, @"PLATFORM_CLOSE 必须交付 onAdClosed 恰一次");
}

- (void)testCloseCompetitionUserThenPlatformStillOnce {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);
    [self.adapter emitUserClose];
    [self.adapter emitClose];
    XCTAssertEqual(self.listener.closedCount, 1, @"两源竞争必须去重为恰一次");
}

- (void)testCloseCompetitionPlatformThenUserStillOnce {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);
    [self.adapter emitClose];
    [self.adapter emitUserClose];
    XCTAssertEqual(self.listener.closedCount, 1, @"两源竞争必须去重为恰一次");
}

#pragma mark - 不触发 onAdClosed 的路径

- (void)testUserCloseOutsideRenderedStateDropped {
    [self enterMaterialReady];
    [self.adapter emitUserClose];
    XCTAssertEqual(self.listener.closedCount, 0, @"未渲染前用户关闭无效（无广告可关）");
}

- (void)testUnbindDoesNotDeliverClose {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);
    [self.impl unbindMaterial];
    [self.adapter emitUserClose];
    [self.adapter emitClose];
    XCTAssertEqual(self.listener.closedCount, 0, @"主动解绑后不得交付 onAdClosed（不伪造用户关闭）");
}

- (void)testDestroyDropsLateCloseFromBothSources {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);
    [self.impl destroy];
    [self.adapter emitUserClose];
    [self.adapter emitClose];
    XCTAssertEqual(self.listener.closedCount, 0, @"销毁后迟到关闭（两源）必须丢弃");
    XCTAssertEqual(self.adapter.destroyCount, 1, @"destroyNative 幂等");
}

- (void)testVideoEndAndDetailCloseDoNotCloseAd {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);
    [self.adapter emitVideoEnd];
    [self.adapter emitDetailClosed];
    [self.adapter emitUserClose];
    XCTAssertEqual(self.listener.closedCount, 1, @"视频结束/详情页关闭不关闭广告；用户关闭恰好一次");
    XCTAssertEqual(self.listener.videoEndCount, 1);
    XCTAssertEqual(self.listener.detailClosedCount, 1);
}

- (void)testMultiInstanceCloseIsolation {
    [self enterMaterialReady];
    XCTAssertTrue([self.impl bindMaterialWithSlots:[self makeValidSlots]]);

    FakeSelfRenderAdapter *adapterB = [[FakeSelfRenderAdapter alloc] init];
    FakeSelfRenderListener *listenerB = [[FakeSelfRenderListener alloc] init];
    FlameNativeAdImpl *implB = [[FlameNativeAdImpl alloc] initWithViewController:self.viewController
                                                               flamePlacementId:@"f-b" placementId:@"t-b"
                                                                        listener:listenerB adapter:adapterB];
    [implB loadWithWidth:300 height:0];
    [adapterB emitDidLoad];
    adapterB.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([implB prepareMaterial]);
    XCTAssertTrue([implB bindMaterialWithSlots:[self makeValidSlots]]);

    [self.adapter emitUserClose];   // A 关闭（FLAME_USER_CLOSE）
    XCTAssertEqual(self.listener.closedCount, 1, @"多实例下关闭事件不得串扰");
    XCTAssertEqual(listenerB.closedCount, 0, @"B 不得收到 A 的关闭");
    XCTAssertEqual(adapterB.teardownRenderRoundCount, 0, @"A 关闭不得清理 B");
    [implB destroy];
}

@end
