//
//  NativeSelfRenderLifecycleTests.m
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S1: lifecycle / state machine / callback attribution /
//  reentrancy / destroy-guard coverage with a deterministic fake adapter.
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

@interface NativeSelfRenderLifecycleTests : XCTestCase
@property (nonatomic, strong) FakeSelfRenderAdapter *adapter;
@property (nonatomic, strong) FakeSelfRenderListener *listener;
@property (nonatomic, strong) UIViewController *viewController;
@property (nonatomic, strong) FlameNativeAdImpl *impl;
@property (nonatomic, strong) NSMutableArray<UIView *> *strongRefs;  // weak 插槽需测试持有强引用
@end

@implementation NativeSelfRenderLifecycleTests

- (void)setUp {
    [super setUp];
    // Impl 的新路径 load 依赖 SDK 已初始化（checkInitialization 守卫），测试前注入状态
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

- (void)tearDown {
    [self.impl destroy];
    self.impl = nil;
    [[FlameSdk sharedInstance] setValue:@0 forKey:@"initState"];
    [super tearDown];
}

#pragma mark - 加载与就绪

- (void)testLoadCallsAdapterExactlyOnce {
    [self.impl loadWithWidth:300 height:0];
    XCTAssertEqual(self.adapter.loadCount, 1);
    [self.impl loadWithWidth:300 height:0]; // Loading 中重复 load 被忽略
    XCTAssertEqual(self.adapter.loadCount, 1, @"loading 期间重复 load 不得再次请求");
}

- (void)testDidLoadTransitionsAndDeliveredOnce {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    XCTAssertEqual(self.listener.loadedCount, 1);
    [self.adapter emitDidLoad]; // 重复成功回调被去重
    XCTAssertEqual(self.listener.loadedCount, 1, @"同一轮重复加载成功回调必须去重");
}

- (void)testLoadFailureReturnsToIdleAndReportsError {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitLoadFailureWithCode:@"32001" desc:@"no fill"];
    XCTAssertEqual(self.listener.errorCount, 1);
    XCTAssertEqualObjects(self.listener.lastErrorCode, @"32001");
    // 失败后可重新 load（Idle 复用）
    [self.impl loadWithWidth:300 height:0];
    XCTAssertEqual(self.adapter.loadCount, 2);
}

- (void)testLateFailureAfterSuccessDoesNotOverrideReady {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    [self.adapter emitLoadFailureWithCode:@"32001" desc:@"late fail"];
    XCTAssertEqual(self.listener.errorCount, 0, @"成功后的迟到失败不得覆盖 Ready 状态");
}

#pragma mark - prepareMaterial

- (void)testPrepareBeforeLoadIsInvalidState {
    BOOL ok = [self.impl prepareMaterial];
    XCTAssertFalse(ok);
    XCTAssertEqual(self.listener.errorCount, 1);
    XCTAssertEqualObjects(self.listener.lastErrorCode, @"INVALID_STATE");
    XCTAssertEqual(self.adapter.prepareCount, 0);
}

- (void)testPrepareDuringLoadingIsInvalidState {
    [self.impl loadWithWidth:300 height:0];
    BOOL ok = [self.impl prepareMaterial];
    XCTAssertFalse(ok);
    XCTAssertEqualObjects(self.listener.lastErrorCode, @"INVALID_STATE");
    XCTAssertEqual(self.adapter.prepareCount, 0);
}

- (void)testPrepareSuccessConsumesExactlyOneOfferAndDeliversMaterial {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    BOOL ok = [self.impl prepareMaterial];
    XCTAssertTrue(ok);
    XCTAssertEqual(self.adapter.prepareCount, 1);
    XCTAssertEqual(self.listener.materialReadyCount, 1);
    XCTAssertNotNil(self.impl.material);
    XCTAssertEqualObjects(self.impl.material.title, @"test-title");
    XCTAssertEqual(self.listener.allEventsOnMainThread, YES);
}

- (void)testDoublePrepareDoesNotConsumeSecondOffer {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    BOOL second = [self.impl prepareMaterial];
    XCTAssertFalse(second, @"重复 prepare 必须拒绝");
    XCTAssertEqualObjects(self.listener.lastErrorCode, @"INVALID_STATE");
    XCTAssertEqual(self.adapter.prepareCount, 1, @"重复 prepare 不得再次消费");
}

- (void)testPrepareFailureKeepsReadyAndReportsCode {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.prepareFailureCode = @"NO_OFFER";
    self.adapter.prepareFailureDesc = @"cache consumed elsewhere";
    BOOL ok = [self.impl prepareMaterial];
    XCTAssertFalse(ok);
    XCTAssertEqual(self.listener.errorCount, 1);
    XCTAssertEqualObjects(self.listener.lastErrorCode, @"NO_OFFER");
    XCTAssertNil(self.impl.material);
    // 失败后仍可重试（状态仍在 Ready）
    self.adapter.prepareFailureCode = nil;
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
}

- (void)testMaterialReadyCallbackCanTriggerLoadWithoutReconsume {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    // 重入：素材就绪回调内触发 load —— MaterialReady 状态必须拒绝，不得再消费
    __weak typeof(self) weakSelf = self;
    self.listener.onMaterialReady = ^{
        [weakSelf.impl loadWithWidth:300 height:0];
    };
    XCTAssertTrue([self.impl prepareMaterial]);
    NSInteger loadedBefore = self.listener.loadedCount;
    XCTAssertEqual(self.adapter.loadCount, 1, @"素材就绪回调内 load 被忽略，未产生第二轮请求");
    XCTAssertEqual(self.listener.loadedCount, loadedBefore, @"MaterialReady 内重入 load 不得产生新的加载回调");
}

#pragma mark - unbind / 复用

- (void)testUnbindReleasesMaterialAndAllowsReuse {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    [self.impl unbindMaterial];
    XCTAssertEqual(self.adapter.unbindCount, 1);
    XCTAssertNil(self.impl.material);
    // Released 后可复用：重新 load -> didLoad -> prepare
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    XCTAssertTrue([self.impl prepareMaterial]);
    XCTAssertEqual(self.adapter.prepareCount, 2);
}

- (void)testUnbindWithoutMaterialIsNoOp {
    [self.impl unbindMaterial];
    XCTAssertEqual(self.adapter.unbindCount, 0);
    XCTAssertEqual(self.listener.errorCount, 0);
}

- (void)testLoadDuringMaterialReadyIsIgnoredUntilUnbind {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    [self.impl loadWithWidth:300 height:0];
    XCTAssertEqual(self.adapter.loadCount, 1, @"持有素材期间 load 必须忽略");
    [self.impl unbindMaterial];
    [self.impl loadWithWidth:300 height:0];
    XCTAssertEqual(self.adapter.loadCount, 2);
}

#pragma mark - destroy 守卫

- (void)testDestroyDropsLateLoadSuccess {
    [self.impl loadWithWidth:300 height:0];
    [self.impl destroy];
    [self.adapter emitDidLoad];
    XCTAssertEqual(self.listener.loadedCount, 0, @"销毁后的迟到加载成功回调必须丢弃");
    XCTAssertEqual(self.adapter.destroyCount, 1);
}

- (void)testDestroyDropsLateLoadFailure {
    [self.impl loadWithWidth:300 height:0];
    [self.impl destroy];
    [self.adapter emitLoadFailureWithCode:@"32001" desc:@"late"];
    XCTAssertEqual(self.listener.errorCount, 0, @"销毁后的迟到失败回调必须丢弃");
}

- (void)testDestroyedInstanceRejectsAllOperations {
    [self.impl destroy];
    [self.impl loadWithWidth:300 height:0];
    BOOL ok = [self.impl prepareMaterial];
    XCTAssertFalse(ok);
    XCTAssertEqual(self.listener.errorCount, 0, @"销毁后不得产生新的业务回调");
    XCTAssertEqual(self.adapter.loadCount, 0);
    XCTAssertEqual(self.adapter.prepareCount, 0);
}

- (void)testDoubleDestroyIsIdempotent {
    [self.impl destroy];
    [self.impl destroy];
    XCTAssertEqual(self.adapter.destroyCount, 1);
}

#pragma mark - 收益归属（Impl 侧契约）

- (void)testRevenueAbsorbedInternallyWhenMaterialHeld {
    // REV：收益数据不再向客户交付（参照原有原生广告契约）；内部接收与窗口归属保持
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    [self.adapter emitRevenue:SelfRenderTestRevenue(@"0.0015")];
    XCTAssertEqual(self.listener.revenueCount, 0, "客户收益回调必须零交付");
    XCTAssertEqual(self.listener.errorCount, 0, "内部吸收不得产生错误回调");
    XCTAssertEqual(self.listener.allEventsOnMainThread, YES);
}

- (void)testRevenueDroppedWithoutMaterial {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    [self.adapter emitRevenue:SelfRenderTestRevenue(@"0.01")];
    XCTAssertEqual(self.listener.revenueCount, 0, @"未持有素材前的收益必须丢弃（不猜测归属）");
}

- (void)testRevenueAbsorbedThroughRenderingAndRenderedStates {
    // REV：素材持有期（MaterialReady/Rendering/Rendered）收益由 SDK 内部吸收，客户零交付
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    FlameNativeAdRenderSlots *slots = [self makeValidSlots];
    XCTAssertTrue([self.impl bindMaterialWithSlots:slots]);
    [self.adapter emitRenderCommit];   // → Rendered
    [self.adapter emitRevenue:SelfRenderTestRevenue(@"0.003")];
    XCTAssertEqual(self.listener.revenueCount, 0, "素材持有期收益必须零交付");
    XCTAssertEqual(self.listener.errorCount, 0);
}

- (void)testRevenueDroppedAfterDestroy {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    [self.impl destroy];
    [self.adapter emitRevenue:SelfRenderTestRevenue(@"0.02")];
    XCTAssertEqual(self.listener.revenueCount, 0, @"销毁后的迟到收益必须丢弃");
}

- (void)testMultiInstanceRevenueZeroCustomerDelivery {
    // REV-11：多实例场景，收益注入实例 A —— A/B 两实例客户监听均零交付，内部吸收无串扰
    FakeSelfRenderAdapter *adapterB = [[FakeSelfRenderAdapter alloc] init];
    FakeSelfRenderListener *listenerB = [[FakeSelfRenderListener alloc] init];
    FlameNativeAdImpl *implB = [[FlameNativeAdImpl alloc] initWithViewController:self.viewController
                                                                flamePlacementId:@"flame-native-b"
                                                                      placementId:@"taku-native-b"
                                                                         listener:listenerB
                                                                          adapter:adapterB];
    // 实例 A（self.impl / self.adapter / self.listener）走到素材持有期
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    [self.adapter emitRevenue:SelfRenderTestRevenue(@"0.005")];
    XCTAssertEqual(self.listener.revenueCount, 0, "实例 A 客户收益零交付");
    XCTAssertEqual(listenerB.revenueCount, 0, "实例 B 不得串扰交付");
    XCTAssertEqual(listenerB.loadedCount, 0);
    [implB destroy];
}

- (void)testRepeatedRevenueEventsAreAbsorbedWithoutDelivery {
    // REV-11：重复收益事件逐次内部吸收，客户始终零交付
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    for (NSInteger i = 0; i < 3; i++) {
        [self.adapter emitRevenue:SelfRenderTestRevenue(@"0.001")];
    }
    XCTAssertEqual(self.listener.revenueCount, 0, "重复收益事件客户零交付");
    XCTAssertEqual(self.listener.errorCount, 0);
}

#pragma mark - 旧接口在自渲染实例上的契约

- (void)testShowInContainerOnSelfRenderInstanceIsRejectedWithoutConsumption {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    [self.impl showInContainer:[[UIView alloc] init]];
    XCTAssertEqual(self.listener.errorCount, 1);
    XCTAssertEqualObjects(self.listener.lastErrorCode, @"INVALID_STATE");
    XCTAssertEqual(self.adapter.prepareCount, 1, @"showInContainer 不得再次消费缓存");
}

- (void)testRenderEventsNeverFireInS1 {
    [self.impl loadWithWidth:300 height:0];
    [self.adapter emitDidLoad];
    self.adapter.materialToReturn = SelfRenderTestMaterial();
    XCTAssertTrue([self.impl prepareMaterial]);
    [self.impl unbindMaterial];
    XCTAssertEqual(self.listener.renderSuccessCount, 0);
    XCTAssertEqual(self.listener.renderFailCount, 0);
    XCTAssertEqual(self.listener.videoStartCount, 0);
    XCTAssertEqual(self.listener.videoEndCount, 0);
    XCTAssertEqual(self.listener.detailClosedCount, 0);
}

#pragma mark - 多实例隔离

- (void)testDestroyingOneInstanceDoesNotAffectAnother {
    FakeSelfRenderAdapter *adapterB = [[FakeSelfRenderAdapter alloc] init];
    FakeSelfRenderListener *listenerB = [[FakeSelfRenderListener alloc] init];
    FlameNativeAdImpl *implB = [[FlameNativeAdImpl alloc] initWithViewController:self.viewController
                                                               flamePlacementId:@"flame-native-b"
                                                                    placementId:@"taku-native-b"
                                                                       listener:listenerB
                                                                        adapter:adapterB];
    [self.impl loadWithWidth:300 height:0];
    [implB loadWithWidth:300 height:0];

    [self.impl destroy];

    [self.adapter emitDidLoad];   // A 已销毁：回调应被丢弃
    XCTAssertEqual(self.listener.loadedCount, 0);

    [adapterB emitDidLoad];       // B 正常交付
    XCTAssertEqual(listenerB.loadedCount, 1);
    XCTAssertEqual(adapterB.destroyCount, 0, @"销毁 A 不得触发 B 的释放");
}

@end
