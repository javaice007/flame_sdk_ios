//
//  AtNativeSelfRenderRenderContext.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S2
//

#import "AtNativeSelfRenderRenderContext.h"
#import "AtNativeAdapter.h"

@interface AtNativeSelfRenderRenderContext ()
@property (nonatomic, copy, readwrite) NSString *renderId;
@property (nonatomic, assign, readwrite) BOOL invalidated;
@property (nonatomic, weak, nullable) AtNativeAdapter *owner;
@end

@implementation AtNativeSelfRenderRenderContext

- (instancetype)initWithOwner:(AtNativeAdapter *)owner {
    self = [super init];
    if (self) {
        _renderId = [[NSUUID UUID] UUIDString];
        _owner = owner;
    }
    return self;
}

- (void)invalidate {
    _invalidated = YES;
    _adView = nil;
}

#pragma mark - ATNativeADDelegate（渲染期 SDK 回调入口）

- (void)didShowNativeAdInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) { return; }
    [_owner adapterRenderContext:self didShowAdView:adView placementID:placementID extra:extra];
}

- (void)didClickNativeAdInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) { return; }
    [_owner adapterRenderContext:self didClickAdView:adView placementID:placementID extra:extra];
}

- (void)didTapCloseButtonInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) { return; }
    [_owner adapterRenderContext:self didTapCloseAdView:adView placementID:placementID extra:extra];
}

- (void)didStartPlayingVideoInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) { return; }
    [_owner adapterRenderContext:self videoStartAdView:adView placementID:placementID extra:extra];
}

- (void)didEndPlayingVideoInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) { return; }
    [_owner adapterRenderContext:self videoEndAdView:adView placementID:placementID extra:extra];
}

- (void)didCloseDetailInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) { return; }
    [_owner adapterRenderContext:self detailClosedAdView:adView placementID:placementID extra:extra];
}

- (void)didDeepLinkOrJumpInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra result:(BOOL)success {
    if (_invalidated) { return; }
    // 仅诊断日志（当前仅 TopOn ADX 返回；无公开回调映射）
    NSLog(@"[FlameSDK][AtNativeSelfRender] deepLink result=%@ renderId=%@", success ? @"YES" : @"NO", _renderId);
}

- (void)didRevenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) { return; }
    [_owner adapterRenderContext:self revenueForPlacementID:placementID extra:extra];
}

@end
