//
//  SelfRenderTestSupport.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "SelfRenderTestSupport.h"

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
- (void)emitClose { [self.selfRenderSink selfRenderAdapterDidTapClose]; }
- (void)emitUserClose { [self.selfRenderSink selfRenderAdapterUserCloseRequested]; }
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
    Class cls = NSClassFromString(@"FlameNativeAdMaterial");
    SEL sel = NSSelectorFromString(@"initWithRenderType:title:desc:ctaText:advertiser:iconImage:iconUrl:mainImage:mainImageUrl:imageUrlList:mainImageSize:rating:source:hasVideo:videoAspectRatio:videoDuration:interactionType:logoUrl:networkFirmId:networkName:");
    NSMethodSignature *sig = [cls instanceMethodSignatureForSelector:sel];
    if (sig == nil) { NSLog(@"FATAL: FlameNativeAdMaterial internal init selector missing"); abort(); }
    id obj = [cls alloc];
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    [inv setSelector:sel];
    [inv setTarget:obj];
    NSInteger renderType = 1;
    NSString *title = @"test-title";
    NSString *desc = @"test-desc";
    NSString *cta = @"test-cta";
    NSString *advertiser = @"test-advertiser";
    NSString *iconUrl = @"https://example.com/icon.png";
    NSString *mainImageUrl = @"https://example.com/main.png";
    NSArray *imageList = @[@"https://example.com/1.png", @"https://example.com/2.png"];
    CGSize mainSize = CGSizeMake(640, 360);
    NSNumber *rating = @4.5;
    NSString *source = @"test-source";
    BOOL hasVideo = NO;
    CGFloat aspect = 0.0;
    NSTimeInterval duration = 0.0;
    NSInteger interaction = 2;
    NSString *logoUrl = @"https://example.com/logo.png";
    NSInteger firmId = 15;
    NSString *firmName = @"CSJ";
    [inv setArgument:&renderType atIndex:2];
    [inv setArgument:&title atIndex:3];
    [inv setArgument:&desc atIndex:4];
    [inv setArgument:&cta atIndex:5];
    [inv setArgument:&advertiser atIndex:6];
    [inv setArgument:&iconUrl atIndex:7];
    [inv setArgument:&mainImageUrl atIndex:9];
    [inv setArgument:&imageList atIndex:10];
    [inv setArgument:&mainSize atIndex:11];
    [inv setArgument:&rating atIndex:12];
    [inv setArgument:&source atIndex:13];
    [inv setArgument:&hasVideo atIndex:14];
    [inv setArgument:&aspect atIndex:15];
    [inv setArgument:&duration atIndex:16];
    [inv setArgument:&interaction atIndex:17];
    [inv setArgument:&logoUrl atIndex:18];
    [inv setArgument:&firmId atIndex:19];
    [inv setArgument:&firmName atIndex:20];
    [inv invoke];
    id result = nil;
    [inv getReturnValue:&result];
    return result;
}


FlameAdRevenueInfo *SelfRenderTestRevenue(NSString *revenueString) {
    Class cls = NSClassFromString(@"FlameAdRevenueInfo");
    SEL sel = NSSelectorFromString(@"initWithPlacementId:networkFirmId:networkName:adFormat:impressionId:revenue:currency:precision:");
    NSMethodSignature *sig = [cls instanceMethodSignatureForSelector:sel];
    if (sig == nil) { NSLog(@"FATAL: FlameAdRevenueInfo internal init selector missing"); abort(); }
    id obj = [cls alloc];
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    [inv setSelector:sel];
    [inv setTarget:obj];
    NSString *placementId = @"flame-native-test";
    NSInteger firmId = 15;
    NSString *networkName = @"CSJ";
    NSString *adFormat = @"Native";
    NSString *impressionId = @"impression-1";
    NSDecimalNumber *revenue = [NSDecimalNumber decimalNumberWithString:revenueString];
    NSString *currency = @"CNY";
    NSString *precision = @"exact";
    [inv setArgument:&placementId atIndex:2];
    [inv setArgument:&firmId atIndex:3];
    [inv setArgument:&networkName atIndex:4];
    [inv setArgument:&adFormat atIndex:5];
    [inv setArgument:&impressionId atIndex:6];
    [inv setArgument:&revenue atIndex:7];
    [inv setArgument:&currency atIndex:8];
    [inv setArgument:&precision atIndex:9];
    [inv invoke];
    id result = nil;
    [inv getReturnValue:&result];
    return result;
}

@end
