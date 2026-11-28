//
//  SelfRenderTestSupport.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "SelfRenderTestSupport.h"
#import "flame_sdk_ios/ads/nativate/FlameNativeAdMaterial+Internal.h"
#import "flame_sdk_ios/ads/nativate/FlameAdRevenueInfo+Internal.h"

#pragma mark - FakeTakuNativeMaterial

@implementation FakeTakuNativeMaterial
- (NSInteger)commentNum { return -1; }
- (NSString *)appSize { return nil; }
@end

#pragma mark - FakeSelfRenderAdapter

@implementation FakeSelfRenderAdapter

@synthesize selfRenderSink = _selfRenderSink;
@synthesize material = _material;

- (void)loadWithWidth:(CGFloat)width height:(CGFloat)height {
    self.loadCount += 1;
}

- (void)loadWithUserId:(NSString *)userId userCustomData:(NSString *)userCustomData width:(CGFloat)width height:(CGFloat)height {
    self.loadCount += 1;
}

- (BOOL)isLoading { return NO; }
- (BOOL)isReady { return YES; }

- (void)showInContainer:(UIView *)container {}
- (void)setRenderType:(NSInteger)renderType {}
- (void)remove {}

- (void)destroy {
    self.destroyCount += 1;
    // 镜像生产 AtNativeAdapter.destroy → teardownRenderRound 恰一次
    self.teardownRenderRoundCount += 1;
}

- (BOOL)prepareMaterial {
    self.prepareCount += 1;
    if (self.prepareFailureCode != nil) {
        [self.selfRenderSink selfRenderAdapterDidFailWithCode:self.prepareFailureCode desc:self.prepareFailureDesc ?: @"fake failure"];
        return NO;
    }
    if (self.materialToReturn == nil) {
        [self.selfRenderSink selfRenderAdapterDidFailWithCode:@"NO_OFFER" desc:@"fake: no material programmed"];
        return NO;
    }
    _material = self.materialToReturn;
    return YES;
}

- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots {
    self.bindCount += 1;
    self.lastSlots = slots;
    if (self.bindFailureCode != nil) {
        if (self.bindTerminalFailure) {
            _material = nil;
            [self.selfRenderSink selfRenderAdapterRenderDidFailTerminalWithCode:self.bindFailureCode desc:@"fake terminal bind failure"];
        } else {
            [self.selfRenderSink selfRenderAdapterRenderDidFailRecoverableWithCode:self.bindFailureCode desc:@"fake recoverable bind failure"];
        }
        return NO;
    }
    [self.selfRenderSink selfRenderAdapterRenderDidCommit];
    return YES;
}

- (void)unbindMaterial {
    self.unbindCount += 1;
    self.teardownRenderRoundCount += 1;
    _material = nil;
}

- (void)emitDidLoad {
    [self.selfRenderSink selfRenderAdapterDidLoad];
}

- (void)emitLoadFailureWithCode:(NSString *)code desc:(NSString *)desc {
    [self.selfRenderSink selfRenderAdapterDidFailWithCode:code desc:desc];
}

- (void)emitRevenue:(FlameAdRevenueInfo *)revenue {
    [self.selfRenderSink selfRenderAdapterRevenueDidArrive:revenue];
}

- (void)emitRenderCommit { [self.selfRenderSink selfRenderAdapterRenderDidCommit]; }
- (void)emitRenderFailRecoverableWithCode:(NSString *)code desc:(NSString *)desc {
    [self.selfRenderSink selfRenderAdapterRenderDidFailRecoverableWithCode:code desc:desc];
}
- (void)emitRenderFailTerminalWithCode:(NSString *)code desc:(NSString *)desc {
    [self.selfRenderSink selfRenderAdapterRenderDidFailTerminalWithCode:code desc:desc];
}
- (void)emitShow { [self.selfRenderSink selfRenderAdapterDidShowAd]; }
- (void)emitClick { [self.selfRenderSink selfRenderAdapterDidClickAd]; }
- (void)emitClose {
    // 镜像生产顺序：适配器先 teardownRenderRound，再通知 sink（Impl 只做状态/回调）
    self.teardownRenderRoundCount += 1;
    _material = nil;
    [self.selfRenderSink selfRenderAdapterDidTapClose];
}
- (void)emitUserClose {
    self.teardownRenderRoundCount += 1;
    _material = nil;
    [self.selfRenderSink selfRenderAdapterUserCloseRequested];
}
- (void)emitVideoStart { [self.selfRenderSink selfRenderAdapterVideoStart]; }
- (void)emitVideoEnd { [self.selfRenderSink selfRenderAdapterVideoEnd]; }
- (void)emitDetailClosed { [self.selfRenderSink selfRenderAdapterDetailClosed]; }

@end

#pragma mark - FakeSelfRenderListener

@implementation FakeSelfRenderListener

- (instancetype)init {
    self = [super init];
    if (self) {
        _allEventsOnMainThread = YES;
    }
    return self;
}

- (void)noteEventThread {
    if (![NSThread isMainThread]) {
        self.allEventsOnMainThread = NO;
    }
}

- (void)onAdLoaded { self.loadedCount += 1; [self noteEventThread]; }

- (void)onAdError:(NSString *)code desc:(NSString *)desc {
    self.errorCount += 1;
    self.lastErrorCode = code;
    self.lastErrorDesc = desc;
    [self noteEventThread];
    if (self.onError) {
        self.onError();
    }
}

- (void)onAdShow { self.showCount += 1; [self noteEventThread]; }
- (void)onAdClicked { self.clickedCount += 1; [self noteEventThread]; }
- (void)onAdClosed { self.closedCount += 1; [self noteEventThread]; }

- (void)onAdMaterialReady:(FlameNativeAdMaterial *)material {
    self.materialReadyCount += 1;
    self.lastMaterial = material;
    [self noteEventThread];
    if (self.onMaterialReady) {
        self.onMaterialReady();
    }
}

- (void)onAdRenderSuccess { self.renderSuccessCount += 1; [self noteEventThread]; }
- (void)onAdRenderFailed:(NSString *)code desc:(NSString *)desc { self.renderFailCount += 1; [self noteEventThread]; }

- (void)onAdRevenue:(FlameAdRevenueInfo *)revenue {
    self.revenueCount += 1;
    self.lastRevenue = revenue;
    [self noteEventThread];
}

- (void)onAdVideoStart { self.videoStartCount += 1; [self noteEventThread]; }
- (void)onAdVideoEnd { self.videoEndCount += 1; [self noteEventThread]; }
- (void)onAdDetailClosed { self.detailClosedCount += 1; [self noteEventThread]; }


#pragma mark - 测试素材构造（内部 init 的 NSInvocation 封装）

FlameNativeAdMaterial *SelfRenderTestMaterial(void) {
    // S3：由 NSInvocation（20 参对齐脆弱，曾因槽位错位段错误击穿 xctest 宿主）
    // 改为 Internal 头类型化直调，杜绝整类崩溃
    return [[FlameNativeAdMaterial alloc]
            initWithRenderType:1
            title:@"test-title"
            desc:@"test-desc"
            ctaText:@"test-cta"
            advertiser:@"test-advertiser"
            iconImage:nil
            iconUrl:@"https://example.com/icon.png"
            mainImage:nil
            mainImageUrl:@"https://example.com/main.png"
            imageUrlList:@[@"https://example.com/1.png", @"https://example.com/2.png"]
            mainImageSize:CGSizeMake(640, 360)
            rating:@4.5
            source:@"test-source"
            hasVideo:NO
            videoAspectRatio:0.0
            videoDuration:0.0
            interactionType:2
            logoUrl:@"https://example.com/logo.png"
            networkFirmId:15
            networkName:@"CSJ"];
}

FlameAdRevenueInfo *SelfRenderTestRevenue(NSString *revenueString) {
    // S3：同上，类型化直调替换 NSInvocation
    return [[FlameAdRevenueInfo alloc]
            initWithPlacementId:@"flame-native-test"
            networkFirmId:15
            networkName:@"CSJ"
            adFormat:@"Native"
            impressionId:@"impression-1"
            revenue:[NSDecimalNumber decimalNumberWithString:revenueString]
            currency:@"CNY"
            precision:@"exact"];
}

@end
