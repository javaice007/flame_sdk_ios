//
//  NativeSelfRenderFactoryTests.m
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S1: factory guards, capability query semantics, TB degradation
//  (nil + exactly-one 14003), legacy listener compatibility.
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

// 真实 Provider（框架内 +load 注册，按选择器访问）
@interface FlameMediationProviderAccess : NSObject
+ (BOOL)supportsSelfRenderNativeOn:(nullable id)provider;
@end
@implementation FlameMediationProviderAccess
+ (BOOL)supportsSelfRenderNativeOn:(id)provider {
    if (provider == nil) return NO;
    if (![provider respondsToSelector:@selector(supportsSelfRenderNative)]) return NO;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:
                         [provider methodSignatureForSelector:@selector(supportsSelfRenderNative)]];
    [inv setSelector:@selector(supportsSelfRenderNative)];
    [inv setTarget:provider];
    [inv invoke];
    BOOL result = NO;
    [inv getReturnValue:&result];
    return result;
}
@end

@interface MinimalNativeListener : NSObject <FlameNativeListener>
@property (nonatomic, assign) NSInteger loadedCount;
@end
@implementation MinimalNativeListener
- (void)onAdLoaded { self.loadedCount += 1; }
- (void)onAdError:(NSString *)code desc:(NSString *)desc {}
- (void)onAdShow {}
- (void)onAdClicked {}
- (void)onAdClosed {}
@end

@interface NativeSelfRenderFactoryTests : XCTestCase
@end

@implementation NativeSelfRenderFactoryTests

- (FlameMediationRouter *)router {
    return [FlameMediationRouter sharedRouter];
}

- (FlameMediationRegistry *)registry {
    return [FlameMediationRegistry sharedRegistry];
}

- (void)seedInitializedState {
    [[FlameSdk sharedInstance] setValue:@2 forKey:@"initState"];   // Initialized
    FlameAppEntity *entity = [[FlameAppEntity alloc] init];
    entity.pIds = [@{ @"flame-native-test" : @"taku-native-test" } mutableCopy];
    [[FlameConfigManager sharedInstance] setValue:entity forKey:@"appEntity"];
}

- (void)resetSdkState {
    [[FlameSdk sharedInstance] setValue:@0 forKey:@"initState"];   // Uninitialized
    [[FlameConfigManager sharedInstance] setValue:nil forKey:@"appEntity"];
    [self.router performSelector:NSSelectorFromString(@"clear")];
}

- (void)setUp {
    [super setUp];
    [self resetSdkState];
}

- (void)tearDown {
    [self resetSdkState];
    [super tearDown];
}

#pragma mark - 能力查询语义（G 能力查询）

- (void)testCapabilityIsNoBeforeInitialization {
    XCTAssertFalse([FlameSdk isSelfRenderNativeSupported],
                   @"初始化成功前聚合线未知，能力查询必须返回 NO");
}

- (void)testCapabilityIsYesOnTKAfterInitialization {
    [self seedInitializedState];
    id tk = [self.registry providerForPlatformCode:@"tk"];
    XCTAssertNotNil(tk);
    [self.router activateProvider:tk];
    XCTAssertTrue([FlameSdk isSelfRenderNativeSupported]);
    XCTAssertTrue([FlameMediationProviderAccess supportsSelfRenderNativeOn:tk]);
}

#if !FLAME_BUILD_TK  // S3：TK-only 测试镜像不编译 TB 胶水；TB 降级契约由 TB 线构建与符号隔离承担
- (void)testCapabilityIsNoOnTBAfterInitialization {
    [self seedInitializedState];
    id tb = [self.registry providerForPlatformCode:@"tb"];
    XCTAssertNotNil(tb);
    [self.router activateProvider:tb];
    XCTAssertFalse([FlameSdk isSelfRenderNativeSupported]);
    XCTAssertFalse([FlameMediationProviderAccess supportsSelfRenderNativeOn:tb]);
}

#pragma mark - 工厂守卫

#endif
- (void)testFactoryBeforeInitializationReturnsNilAndReports14000 {
    FakeSelfRenderListener *listener = [[FakeSelfRenderListener alloc] init];
    id ad = [FlameSdk createSelfRenderNativeAdWithViewController:[[UIViewController alloc] init]
                                                    placementId:@"flame-native-test"
                                                       listener:listener];
    XCTAssertNil(ad);
    XCTAssertEqual(listener.errorCount, 1);
    XCTAssertEqualObjects(listener.lastErrorCode, @"14000");
}

- (void)testFactoryWithUnknownPlacementReports14004 {
    [self seedInitializedState];
    id tk = [self.registry providerForPlatformCode:@"tk"];
    [self.router activateProvider:tk];
    FakeSelfRenderListener *listener = [[FakeSelfRenderListener alloc] init];
    id ad = [FlameSdk createSelfRenderNativeAdWithViewController:[[UIViewController alloc] init]
                                                    placementId:@"flame-unknown-placement"
                                                       listener:listener];
    XCTAssertNil(ad);
    XCTAssertEqual(listener.errorCount, 1);
    XCTAssertEqualObjects(listener.lastErrorCode, @"14004");
}

- (void)testFactoryOnTKReturnsInstanceWithoutError {
    [self seedInitializedState];
    id tk = [self.registry providerForPlatformCode:@"tk"];
    [self.router activateProvider:tk];
    FakeSelfRenderListener *listener = [[FakeSelfRenderListener alloc] init];
    id ad = [FlameSdk createSelfRenderNativeAdWithViewController:[[UIViewController alloc] init]
                                                    placementId:@"flame-native-test"
                                                       listener:listener];
    XCTAssertNotNil(ad);
    XCTAssertTrue([ad conformsToProtocol:@protocol(FlameSelfRenderNativeAd)]);
    XCTAssertNil([ad material]);
    [(id<FlameNativeAd>)ad destroy];   // 未触发任何 SDK 请求（未调用 load）
    XCTAssertEqual(listener.errorCount, 0);
}

#if !FLAME_BUILD_TK  // S3：TK-only 测试镜像不编译 TB 胶水；TB 降级契约由 TB 线构建与符号隔离承担
- (void)testFactoryOnTBReturnsNilWithExactlyOne14003 {
    [self seedInitializedState];
    id tb = [self.registry providerForPlatformCode:@"tb"];
    [self.router activateProvider:tb];
    FakeSelfRenderListener *listener = [[FakeSelfRenderListener alloc] init];
    id ad = [FlameSdk createSelfRenderNativeAdWithViewController:[[UIViewController alloc] init]
                                                    placementId:@"flame-native-test"
                                                       listener:listener];
    XCTAssertNil(ad);
    XCTAssertEqual(listener.errorCount, 1, @"TB 不支持：必须恰好回调一次");
    XCTAssertEqualObjects(listener.lastErrorCode, @"14003");
    XCTAssertEqual(listener.allEventsOnMainThread, YES);
}

#pragma mark - 旧宿主 Listener 兼容

#endif
- (void)testLegacyListenerWithoutOptionalMethodsWorks {
    [self seedInitializedState];
    id tk = [self.registry providerForPlatformCode:@"tk"];
    [self.router activateProvider:tk];
    MinimalNativeListener *listener = [[MinimalNativeListener alloc] init];
    id ad = [FlameSdk createSelfRenderNativeAdWithViewController:[[UIViewController alloc] init]
                                                    placementId:@"flame-native-test"
                                                       listener:listener];
    XCTAssertNotNil(ad);
    [ad loadWithWidth:300 height:0];    // 真实 TK 适配器 load（SDK 未 start：不应崩溃）
    [(id<FlameNativeAd>)ad destroy];
    XCTAssertEqual(listener.loadedCount, 0);
}

@end
