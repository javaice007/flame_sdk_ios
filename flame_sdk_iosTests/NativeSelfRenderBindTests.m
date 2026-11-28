//
//  NativeSelfRenderBindTests.m
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S2: bind API state machine (Rendering/Rendered), close flow,
//  class A/B failures, event semantics (video/detail ≠ close), isolation.
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

@interface NativeSelfRenderBindTests : XCTestCase
@property (nonatomic, strong) FakeSelfRenderAdapter *adapter;
@property (nonatomic, strong) FakeSelfRenderListener *listener;
@property (nonatomic, strong) UIViewController *viewController;
@property (nonatomic, strong) FlameNativeAdImpl *impl;
@property (nonatomic, strong) FlameNativeAdRenderSlots *slots;
@property (nonatomic, strong) NSMutableArray<UIView *> *strongRefs;
@end

@implementation NativeSelfRenderBindTests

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
    self.strongRefs = [NSMutableArray array];   // weak 插槽需测试持有强引用
    [self enterMaterialReady];
}

- (void)tearDown {
    [self.impl destroy];
    self.impl = nil;
    [[FlameSdk sharedInstance] setValue:@0 forKey:@"initState"];
    [super tearDown];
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
    [self.strongRefs addObject:container];
    [self.strongRefs addObject:root];
    [self.strongRefs addObject:close];
    [self.strongRefs addObject:title];
    [self.strongRefs addObject:cta];
    FlameNativeAdRenderSlots *slots = [[FlameNativeAdRenderSlots alloc] init];
    slots.containerView = container;
    slots.adRootView = root;
    slots.dislikeButton = close;
    slots.titleLabel = title;
    slots.clickableViews = @[ title, cta ];
    return slots;
}

- (void)enterMaterialReady {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
}

#pragma mark - 绑定成功与状态

- (void)testBindSuccessEntersRenderedAndFiresRenderSuccess {
    self.slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);
    XCTAssertEqual(self.adapter.bindCount, 1);
    XCTAssertEqual(self.listener.renderSuccessCount, 1);
    XCTAssertEqual(self.listener.renderFailCount, 0);
    // Rendered 状态下的展示事件正常交付
    [self.adapter emitShow];
    XCTAssertEqual(self.listener.showCount, 1);
    XCTAssertEqual(self.listener.allEventsOnMainThread, YES);
}

#pragma mark - 参数/状态错位（不消耗缓存）

- (void)testBindBeforeMaterialReadyFailsWithoutConsuming {
    // tearDown 之外新建一个 Idle 实例
    FakeSelfRenderAdapter *a = [[FakeSelfRenderAdapter alloc] init];
    FakeSelfRenderListener *l = [[FakeSelfRenderListener alloc] init];
    FlameNativeAdImpl *impl = [[FlameNativeAdImpl alloc] initWithViewController:self.viewController
                                                              flamePlacementId:@"f2" placementId:@"t2"
                                                                       listener:l adapter:a];
    BOOL ok = [impl bindMaterialWithSlots:[self makeValidSlots]];
    XCTAssertFalse(ok);
    XCTAssertEqual(l.renderFailCount, 1);
    XCTAssertEqual(a.bindCount, 0, @"状态错位不得触达适配器绑定");
    [impl destroy];
}

#pragma mark - A 类失败（可修正重绑，不再消费）

- (void)testBindRecoverableFailureKeepsMaterialReadyAndRebindAllowed {
    self.slots = [self makeValidSlots];
    self.adapter.bindFailureCode = @"14002";
    self.adapter.bindTerminalFailure = NO;
    BOOL ok = [self.impl bindMaterialWithSlots:self.slots];
    XCTAssertFalse(ok);
    XCTAssertEqual(self.listener.renderFailCount, 1);
    XCTAssertEqualObjects(self.listener.lastErrorCode, nil, @"A 类失败走 onAdRenderFailed，不走 onAdError");
    // 修正后重绑成功；prepareCount 不变（未再次消费）
    self.adapter.bindFailureCode = nil;
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);
    XCTAssertEqual(self.adapter.bindCount, 2);
    XCTAssertEqual(self.adapter.prepareCount, 1);
    XCTAssertEqual(self.listener.renderSuccessCount, 1);
}

#pragma mark - B 类失败（素材作废，实例回 Released）

- (void)testBindTerminalFailureReleasesMaterial {
    self.slots = [self makeValidSlots];
    self.adapter.bindFailureCode = @"RENDER_FAILED";
    self.adapter.bindTerminalFailure = YES;
    BOOL ok = [self.impl bindMaterialWithSlots:self.slots];
    XCTAssertFalse(ok);
    XCTAssertEqual(self.listener.renderFailCount, 1);
    XCTAssertNil(self.impl.material, @"B 类失败后素材必须释放");
    // Released 状态：重新 load 复活
    [self.impl loadWithWidth:300 height:0];
    XCTAssertEqual(self.adapter.loadCount, 2);
}

#pragma mark - 关闭流程（恰一次 + 资源清理）

- (void)testUserCloseReleasesAndFiresClosedExactlyOnce {
    self.slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);
    [self.adapter emitClose];
    XCTAssertEqual(self.listener.closedCount, 1);
    XCTAssertNil(self.impl.material);
    XCTAssertEqual(self.adapter.teardownRenderRoundCount, 1);
    // 重复关闭/后续关闭被丢弃
    [self.adapter emitClose];
    XCTAssertEqual(self.listener.closedCount, 1);
    // 关闭后无需再 destroy 即可复用
    [self.impl loadWithWidth:300 height:0];
    XCTAssertEqual(self.adapter.loadCount, 2);
}

- (void)testUnbindAfterRenderDoesNotForgeClose {
    self.slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);
    [self.impl unbindMaterial];
    XCTAssertEqual(self.listener.closedCount, 0, @"宿主解绑不得伪造 onAdClosed");
    XCTAssertEqual(self.adapter.teardownRenderRoundCount, 1);
}

- (void)testDestroyDoesNotForgeClose {
    self.slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);
    [self.impl destroy];
    XCTAssertEqual(self.listener.closedCount, 0);
    XCTAssertEqual(self.adapter.teardownRenderRoundCount, 1);
}

#pragma mark - 事件语义（D1）

- (void)testVideoEndAndDetailClosedDoNotCloseAd {
    self.slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);
    [self.adapter emitVideoStart];
    [self.adapter emitVideoEnd];
    [self.adapter emitDetailClosed];
    XCTAssertEqual(self.listener.videoStartCount, 1);
    XCTAssertEqual(self.listener.videoEndCount, 1);
    XCTAssertEqual(self.listener.detailClosedCount, 1);
    XCTAssertEqual(self.listener.closedCount, 0, @"视频结束/落地页关闭不得触发 onAdClosed");
    XCTAssertEqual(self.adapter.teardownRenderRoundCount, 0, @"不得移除广告");
    // 点击交付
    [self.adapter emitClick];
    XCTAssertEqual(self.listener.clickedCount, 1);
}

#pragma mark - 渲染中销毁与迟到回调

- (void)testEventsAfterDestroyAreDropped {
    self.slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);
    [self.impl destroy];
    [self.adapter emitShow];
    [self.adapter emitClick];
    [self.adapter emitClose];
    XCTAssertEqual(self.listener.showCount, 0);
    XCTAssertEqual(self.listener.clickedCount, 0);
    XCTAssertEqual(self.listener.closedCount, 0);
}

#pragma mark - 多实例隔离

- (void)testCloseOfOneInstanceDoesNotAffectAnother {
    self.slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:self.slots]);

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

    [self.adapter emitClose];   // A 关闭
    XCTAssertEqual(self.listener.closedCount, 1);
    XCTAssertEqual(adapterB.teardownRenderRoundCount, 0, @"A 关闭不得清理 B");
    [adapterB emitShow];
    XCTAssertEqual(listenerB.showCount, 1, @"B 的展示事件不受影响");
    XCTAssertEqual(self.listener.allEventsOnMainThread, YES);
    XCTAssertEqual(listenerB.allEventsOnMainThread, YES);
    [implB destroy];
}

@end
