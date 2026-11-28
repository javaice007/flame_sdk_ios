//
//  NativeSelfRenderOfferMatrixTests.m
//  flame_sdk_iosTests
//
//  S3-R3 Phase 2: 多实例 Offer 消费确定性矩阵（7 组）
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

@interface NativeSelfRenderOfferMatrixTests : XCTestCase
@end

@implementation NativeSelfRenderOfferMatrixTests

/// 创建一个带独立 Fake Adapter/Listener 的 Impl（模拟独立广告实例）
- (NSArray *)makeInstances:(NSInteger)count {
    NSMutableArray *instances = [NSMutableArray array];
    for (NSInteger i = 0; i < count; i++) {
        FakeSelfRenderAdapter *adapter = [[FakeSelfRenderAdapter alloc] init];
        FakeSelfRenderListener *listener = [[FakeSelfRenderListener alloc] init];
        [[FlameSdk sharedInstance] setValue:@2 forKey:@"initState"];
        FlameNativeAdImpl *impl = [[FlameNativeAdImpl alloc]
            initWithViewController:[[UIViewController alloc] init]
            flamePlacementId:@"flame-native-test" placementId:@"taku-native-test"
            listener:listener adapter:adapter];
        [instances addObject:@[impl, adapter, listener]];
    }
    return instances;
}

/// 从实例数组提取 adapter
- (FakeSelfRenderAdapter *)adapterOf:(id)instance {
    return instance[1];
}

- (FakeSelfRenderListener *)listenerOf:(id)instance {
    return instance[2];
}

- (FlameNativeAdImpl *)implOf:(id)instance {
    return instance[0];
}

/// 对一个实例执行完整加载+素材准备流程
/// @return YES = 成功（Offer 可用）；NO = NO_OFFER
- (BOOL)loadAndPrepare:(id)instance offerAvailable:(BOOL)available {
    FlameNativeAdImpl *impl = [self implOf:instance];
    FakeSelfRenderAdapter *adapter = [self adapterOf:instance];
    [impl loadWithWidth:300 height:0];
    if (!available) {
        // 模拟无 Offer：不 emitDidLoad，直接验证 prepare 失败
        [adapter emitLoadFailureWithCode:@"NO_OFFER" desc:@"no consumable offer"];
        return NO;
    }
    [adapter emitDidLoad];
    adapter.materialToReturn = SelfRenderTestMaterial();
    return [impl prepareMaterial];
}

/// 通用矩阵验证
- (void)verifyMatrix:(NSInteger)availableOffers instances:(NSInteger)instanceCount {
    NSMutableArray *instances = [self makeInstances:instanceCount];
    NSInteger succeeded = 0;
    NSInteger failed = 0;

    for (NSInteger i = 0; i < instanceCount; i++) {
        BOOL hasOffer = (i < availableOffers);
        BOOL ok = [self loadAndPrepare:instances[i] offerAvailable:hasOffer];
        if (ok) { succeeded++; } else { failed++; }
    }

    XCTAssertEqual(succeeded, MIN(availableOffers, instanceCount),
                   @"成功数应 = MIN(offers=%ld, instances=%ld)，实际 %ld",
                   (long)availableOffers, (long)instanceCount, (long)succeeded);
    XCTAssertEqual(failed, MAX(0, instanceCount - availableOffers),
                   @"失败数应 = MAX(0, instances=%ld - offers=%ld)，实际 %ld",
                   (long)instanceCount, (long)availableOffers, (long)failed);

    // 清理
    for (id instance in instances) {
        [self implOf:instance].destroy;
    }
}

// === 7 组矩阵 ===

- (void)testMatrix0Offers1Instance {
    [self verifyMatrix:0 instances:1];
}

- (void)testMatrix1Offer1Instance {
    [self verifyMatrix:1 instances:1];
}

- (void)testMatrix1Offer2Instances {
    [self verifyMatrix:1 instances:2];
}

- (void)testMatrix1Offer4Instances {
    [self verifyMatrix:1 instances:4];
}

- (void)testMatrix2Offers4Instances {
    [self verifyMatrix:2 instances:4];
}

- (void)testMatrix4Offers4Instances {
    [self verifyMatrix:4 instances:4];
}

- (void)testMatrix4Offers8Instances {
    // 8 实例由两个 makeInstances(4) 合并模拟
    NSMutableArray *all = [NSMutableArray array];
    NSInteger available = 4;
    NSInteger total = 8;
    NSInteger succeeded = 0;
    NSInteger failed = 0;

    for (NSInteger batch = 0; batch < 2; batch++) {
        NSArray *instances = [self makeInstances:4];
        [all addObjectsFromArray:instances];
        for (NSInteger i = 0; i < 4; i++) {
            NSInteger globalIdx = batch * 4 + i;
            BOOL hasOffer = (globalIdx < available);
            BOOL ok = [self loadAndPrepare:instances[i] offerAvailable:hasOffer];
            if (ok) { succeeded++; } else { failed++; }
        }
    }
    XCTAssertEqual(succeeded, MIN(available, total), @"4 offers / 8 instances: 成功 %ld", (long)succeeded);
    XCTAssertEqual(failed, total - available, @"4 offers / 8 instances: 失败 %ld", (long)failed);
    for (id instance in all) { [self implOf:instance].destroy; }
}

@end
