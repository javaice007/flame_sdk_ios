//
//  NativeMaterialSnapshotTests.m
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S1: material snapshot mapping (image/url dual channel, multi
//  image, interaction mapping, nullables) against a fully programmable fake
//  Taku material.
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

// 真实快照构建器在框架内（类名运行时查找 + NSInvocation 调用）
static id SnapshotFromMaterial(id material, NSInteger firmId, NSString *firmName) {
    Class cls = NSClassFromString(@"AtNativeMaterialSnapshotBuilder");
    XCTAssertNotNil(cls, @"AtNativeMaterialSnapshotBuilder missing from framework");
    SEL sel = NSSelectorFromString(@"snapshotFromMaterial:firmId:firmName:");
    NSMethodSignature *sig = [cls methodSignatureForSelector:sel];
    XCTAssertNotNil(sig, @"snapshot builder selector missing");
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    [inv setTarget:cls];
    [inv setSelector:sel];
    [inv setArgument:&material atIndex:2];
    [inv setArgument:&firmId atIndex:3];
    [inv setArgument:&firmName atIndex:4];
    [inv invoke];
    id ret = nil;
    [inv getReturnValue:&ret];
    return ret;
}

@interface NativeMaterialSnapshotTests : XCTestCase
@end

@implementation NativeMaterialSnapshotTests

- (void)setUp {
    [super setUp];
    // S3-R1 根治：SnapshotFromMaterial 触发 Taku/注册表初始化，AnyThinkSDK 集成校验
    // 在"未初始化即调用"时直接 exit(0)（宿主瞬死、无崩溃报告——exit-65 真因）。
    // 测试环境按官方 API 预初始化 Taku（测试位凭证，与 Demo 一致），校验通过后不再退出。
    if (NSClassFromString(@"ATAPI") != nil) {
        Class atsdk = NSClassFromString(@"ATSDK");
        id shared = [atsdk performSelector:NSSelectorFromString(@"sharedInstance")];
        SEL startSel = NSSelectorFromString(@"startWithAppID:appKey:error:");
        if ([shared respondsToSelector:startSel]) {
            NSMethodSignature *sig = [atsdk instanceMethodSignatureForSelector:startSel];
            NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
            [inv setTarget:shared];
            [inv setSelector:startSel];
            NSString *appID = @"b64032443515";
            NSString *appKey = @"11710c8515a6f980bf9578572cdf4844";
            __unsafe_unretained id appIDArg = appID;
            __unsafe_unretained id appKeyArg = appKey;
            NSError *err = nil;
            __unsafe_unretained NSError *errArg = err;
            [inv setArgument:&appIDArg atIndex:2];
            [inv setArgument:&appKeyArg atIndex:3];
            [inv setArgument:&errArg atIndex:4];
            [inv invoke];
        }
    }
}

- (FakeTakuNativeMaterial *)baseMaterial {
    FakeTakuNativeMaterial *m = [[FakeTakuNativeMaterial alloc] init];
    m.nativeAdRenderType = 1;    // ATNativeAdRenderSelfRender
    m.isExpressAd = NO;
    m.interactionType = 2;       // URL
    m.title = @"t";
    return m;
}

- (id)snapshotFrom:(FakeTakuNativeMaterial *)m {
    return SnapshotFromMaterial(m, 15, @"CSJ");
}

- (void)testNilMaterialYieldsNilSnapshot {
    XCTAssertNil(SnapshotFromMaterial(nil, 15, nil));
}

- (void)testImageOnlyMaterialIsUsable {
    FakeTakuNativeMaterial *m = [self baseMaterial];
    UIImage *img = [[UIImage alloc] init];
    m.mainImage = img;
    m.imageUrl = nil;
    id s = [self snapshotFrom:m];
    XCTAssertNotNil(s);
    XCTAssertEqualObjects([(id) s mainImageUrl], nil);
    XCTAssertNotNil([(id) s mainImage]);
}

- (void)testUrlOnlyMaterialIsUsable {
    FakeTakuNativeMaterial *m = [self baseMaterial];
    m.mainImage = nil;
    m.imageUrl = @"https://example.com/main.png";
    id s = [self snapshotFrom:m];
    XCTAssertNotNil(s);
    XCTAssertEqualObjects([(id) s mainImageUrl], @"https://example.com/main.png");
}

- (void)testBothImageAndUrlArePreserved {
    FakeTakuNativeMaterial *m = [self baseMaterial];
    UIImage *img = [[UIImage alloc] init];
    m.mainImage = img;
    m.imageUrl = @"https://example.com/main.png";
    id s = [self snapshotFrom:m];
    XCTAssertNotNil([(id) s mainImage]);
    XCTAssertEqualObjects([(id) s mainImageUrl], @"https://example.com/main.png");
}

- (void)testAllEmptyMaterialStillProducesSnapshot {
    FakeTakuNativeMaterial *m = [[FakeTakuNativeMaterial alloc] init];
    m.nativeAdRenderType = 1;
    id s = [self snapshotFrom:m];
    // 严格自渲染策略下快照存在（素材完整性判定在 S2 渲染期，不得提前过滤）
    XCTAssertNotNil(s);
    XCTAssertEqualObjects([(id) s mainImageUrl], nil);
    XCTAssertEqual([(id) s imageUrlList].count, 0);
}

- (void)testMultiImageListIsCopied {
    FakeTakuNativeMaterial *m = [self baseMaterial];
    m.imageList = @[@"u1", @"u2", @"u3"];
    id s = [self snapshotFrom:m];
    XCTAssertEqual([(id) s imageUrlList].count, 3);
    XCTAssertEqualObjects([(id) s imageUrlList][2], @"u3");
}

- (void)testInteractionMapping {
    NSArray<NSNumber *> *raws = @[@0, @1, @2, @3, @4, @5, @6, @7, @8, @9, @100, @999];
    NSArray<NSNumber *> *expect = @[
        @(FlameNativeAdInteractionTypeUnknown),
        @(FlameNativeAdInteractionTypeNone),
        @(FlameNativeAdInteractionTypeOpenURL),
        @(FlameNativeAdInteractionTypeInAppPage),
        @(FlameNativeAdInteractionTypeDownload),
        @(FlameNativeAdInteractionTypeDial),
        @(FlameNativeAdInteractionTypeSMS),
        @(FlameNativeAdInteractionTypeEmail),
        @(FlameNativeAdInteractionTypeVideoDetail),
        @(FlameNativeAdInteractionTypeWechat),
        @(FlameNativeAdInteractionTypeOther),
        @(FlameNativeAdInteractionTypeOther),  // 未知原样 → Other
    ];
    for (NSUInteger i = 0; i < raws.count; i++) {
        FakeTakuNativeMaterial *m = [self baseMaterial];
        m.interactionType = raws[i].integerValue;
        id s = [self snapshotFrom:m];
        XCTAssertEqual([(id) s interactionType], expect[i].integerValue,
                       @"interaction raw %@ must map correctly", raws[i]);
    }
}

- (void)testVideoFieldsMapping {
    FakeTakuNativeMaterial *m = [self baseMaterial];
    m.isVideoContents = YES;
    m.videoAspectRatio = 1.777;
    m.videoDuration = 15;
    id s = [self snapshotFrom:m];
    XCTAssertEqual([(id) s hasVideo], YES);
    XCTAssertEqual([(id) s videoAspectRatio], 1.777);
    XCTAssertEqual([(id) s videoDuration], 15);
}

- (void)testRenderTypeIsAlwaysSelfRenderAndDiagnosticFields {
    FakeTakuNativeMaterial *m = [self baseMaterial];
    id s = [self snapshotFrom:m];
    XCTAssertEqual([(id) s renderType], FlameNativeRenderTypeSelfRender);
    XCTAssertEqual([(id) s networkFirmId], 15);
    XCTAssertEqualObjects([(id) s networkName], @"CSJ");
    XCTAssertEqualObjects([(id) s logoUrl], nil);
}

@end
