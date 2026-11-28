//
//  FlameNativeAdImpl.m
//  flame_sdk_ios
//
//  Created by Flame on 2026/1/23.
//  IOS-NATIVE-S1: adds the host self-render mode (state machine, event sink,
//  main-thread delivery) while keeping the legacy showInContainer: path
//  behavior-compatible (D2: legacy adapter-level resource hardening only).
//

#import "FlameNativeAdImpl.h"
#import "FlameNativeAdImpl+Internal.h"
#import "FlameAdapterManager.h"
#import "FlameLogger.h"
#import "FlameErrorCode.h"

// 业务状态机单一入口（统一状态权威：状态写入仅经 transitionToState:）
@interface FlameNativeAdImpl () <FlameSelfRenderNativeAd, FlameNativeSelfRenderEventSink>
@property (nonatomic, assign, readwrite) FlameNativeSelfRenderState selfRenderState;
@property (nonatomic, assign) BOOL selfRenderMode;
@property (nonatomic, copy) NSString *flamePlacementId;
@property (nonatomic, assign) BOOL deliveredLoadedForCurrentRound;
/// prepareMaterial 执行中标记：用于区分"素材准备失败"（必须上报）与
/// "成功后的迟到加载失败"（丢弃，不覆盖 Ready 状态）
@property (nonatomic, assign) BOOL preparingMaterial;
@end

@implementation FlameNativeAdImpl

@synthesize placementId = _placementId;
@synthesize listener = _listener;
@synthesize adapter = _adapter;
@synthesize selfRenderState = _selfRenderState;

#pragma mark - Initializers

// 旧路径初始化器（行为不变）
- (instancetype)initWithViewController:(UIViewController *)viewController
                           placementId:(NSString *)placementId
                              listener:(id<FlameNativeListener>)listener
                               adapter:(id<FlameNativeAdapterProtocol>)adapter {
    self = [super init];
    if (self) {
        _viewController = viewController;
        _placementId = [placementId copy];
        _listener = listener;
        _adapter = adapter;
        _selfRenderMode = NO;
    }
    return self;
}

// 自渲染模式初始化器（FlameSdk 自渲染工厂专用）
- (instancetype)initWithViewController:(UIViewController *)viewController
                    flamePlacementId:(NSString *)flamePlacementId
                         placementId:(NSString *)placementId
                            listener:(id<FlameNativeListener>)listener
                             adapter:(id<FlameNativeSelfRenderAdapterProtocol>)adapter {
    self = [super init];
    if (self) {
        _viewController = viewController;
        _flamePlacementId = [flamePlacementId copy];
        _placementId = [placementId copy];
        _listener = listener;
        _adapter = adapter;
        _selfRenderMode = YES;
        _selfRenderState = FlameNativeSelfRenderStateIdle;
        adapter.selfRenderSink = self;
    }
    return self;
}

#pragma mark - Common helpers

- (void)runOnMain:(void (^)(void))block {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

- (NSString *)stateName:(FlameNativeSelfRenderState)state {
    switch (state) {
        case FlameNativeSelfRenderStateIdle:          return @"Idle";
        case FlameNativeSelfRenderStateLoading:       return @"Loading";
        case FlameNativeSelfRenderStateReady:         return @"Ready";
        case FlameNativeSelfRenderStateMaterialReady: return @"MaterialReady";
        case FlameNativeSelfRenderStateRendering:     return @"Rendering";
        case FlameNativeSelfRenderStateRendered:      return @"Rendered";
        case FlameNativeSelfRenderStateReleased:      return @"Released";
        case FlameNativeSelfRenderStateDestroyed:     return @"Destroyed";
    }
}

#pragma mark - State transition (single entry)

- (void)transitionToState:(FlameNativeSelfRenderState)to {
    if (self.selfRenderState == to) {
        return;
    }
    if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
        [FlameLogger w:@"[NativeSelfRender] BUG: transition out of terminal Destroyed blocked"];
        return;
    }
    [FlameLogger i:[NSString stringWithFormat:@"[NativeSelfRender] state: %@ -> %@ (impl=%p flameId=%@)",
                    [self stateName:self.selfRenderState], [self stateName:to],
                    (void *)self, self.flamePlacementId]];
    self.selfRenderState = to;
}

- (void)deliverToHostOnMain:(void (^)(id<FlameNativeListener> listener))delivery {
    [self runOnMain:^{
        id<FlameNativeListener> listener = self.listener;
        if (listener == nil || self.selfRenderMode == NO) {
            return;
        }
        delivery(listener);
    }];
}

- (void)notifyHostError:(NSString *)code desc:(NSString *)desc {
    [FlameLogger e:[NSString stringWithFormat:@"[NativeSelfRender] onAdError: code=%@ desc=%@", code, desc]];
    [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
        if ([listener respondsToSelector:@selector(onAdError:desc:)]) {
            [listener onAdError:code desc:desc];
        }
    }];
}

#pragma mark - FlameNativeAd (legacy path: unchanged behavior)

- (void)loadWithWidth:(CGFloat)width height:(CGFloat)height {
    [self loadWithUserId:nil userCustomData:nil width:width height:height];
}

- (void)loadWithUserId:(NSString *)userId userCustomData:(NSString *)userCustomData
                 width:(CGFloat)width height:(CGFloat)height {
    if (self.selfRenderMode == NO) {
        // 旧路径：行为逐字节保持
        if (![FlameAdapterManager checkInitialization]) return;
        [FlameLogger i:@"Start loading native Ad"];
        [self.adapter loadWithUserId:userId userCustomData:userCustomData width:width height:height];
        return;
    }

    // 自渲染路径：主线程串行化处理
    [self runOnMain:^{
        if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
            [FlameLogger w:@"[NativeSelfRender] load ignored: destroyed"];
            return;
        }
        if (self.selfRenderState == FlameNativeSelfRenderStateLoading) {
            [FlameLogger w:@"[NativeSelfRender] load ignored: a load is already in flight"];
            return;
        }
        if (self.selfRenderState == FlameNativeSelfRenderStateMaterialReady) {
            [FlameLogger w:@"[NativeSelfRender] load ignored: material is held, call unbindMaterial first"];
            return;
        }
        if (![FlameAdapterManager checkInitialization]) {
            return;
        }
        [FlameLogger i:@"Start loading self-render native Ad"];
        self.deliveredLoadedForCurrentRound = NO;
        [self transitionToState:FlameNativeSelfRenderStateLoading];
        [(id<FlameNativeSelfRenderAdapterProtocol>)self.adapter loadWithUserId:userId
                                                              userCustomData:userCustomData
                                                                      width:width
                                                                     height:height];
    }];
}

- (BOOL)isLoading {
    if (self.selfRenderMode == NO) {
        if (![FlameAdapterManager checkInitialization]) return NO;
        return [self.adapter isLoading];
    }
    return [self.adapter isLoading];
}

- (BOOL)isReady {
    if (self.selfRenderMode == NO) {
        if (![FlameAdapterManager checkInitialization]) return NO;
        return [self.adapter isReady];
    }
    return [self.adapter isReady];
}

#pragma mark - FlameNativeAd (show / renderType / remove / destroy)

- (void)showInContainer:(id)container {
    if (self.selfRenderMode == NO) {
        // 旧路径：行为逐字节保持
        if ([self isReady]) {
            [FlameLogger i:@"Show Native Ad"];
            [self.adapter showInContainer:container];
        } else {
            [FlameLogger i:@"Native Ad is not ready to show"];
        }
        return;
    }
    // 自渲染路径契约：不支持 showInContainer:（不消费缓存），回调 INVALID_STATE
    [self runOnMain:^{
        if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
            [FlameLogger w:@"[NativeSelfRender] showInContainer ignored: destroyed"];
            return;
        }
        [self notifyHostError:ERROR_CODE_INVALID_STATE
                         desc:@"showInContainer: is not supported on host self-render native ads; "
                              @"use prepareMaterial + bindMaterialWithSlots: (landing in S2). No cache consumed."];
    }];
}

- (void)setRenderType:(FlameNativeRenderType)renderType {
    if (self.selfRenderMode == NO) {
        _renderType = renderType;
        [self.adapter setRenderType:renderType];
        [FlameLogger i:[NSString stringWithFormat:@"Set Native Ad render type: %@",
                        renderType == FlameNativeRenderTypeExpress ? @"Express" : @"SelfRender"]];
        return;
    }
    [FlameLogger w:@"[NativeSelfRender] setRenderType ignored: self-render instances render material via host UI (strict self-render)"];
}

- (void)remove {
    if (self.selfRenderMode == NO) {
        if (![FlameAdapterManager checkInitialization]) return;
        [self.adapter remove];
        return;
    }
    [FlameLogger i:@"[NativeSelfRender] remove: nothing is mounted in S1 (no-op; S2 removes the mounted wrapper view)"];
}

- (void)destroy {
    if (self.selfRenderMode == NO) {
        if (![FlameAdapterManager checkInitialization]) return;
        [self.adapter destroy];
        return;
    }
    [self runOnMain:^{
        if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
            return;
        }
        [self transitionToState:FlameNativeSelfRenderStateDestroyed];
        [(id<FlameNativeSelfRenderAdapterProtocol>)self.adapter destroy];
        [FlameLogger i:@"[NativeSelfRender] destroyed (terminal; later callbacks are dropped by request contexts)"];
    }];
}

#pragma mark - FlameSelfRenderNativeAd

- (nullable FlameNativeAdMaterial *)material {
    if (self.selfRenderMode == NO) {
        return nil;
    }
    return [(id<FlameNativeSelfRenderAdapterProtocol>)self.adapter material];
}

- (BOOL)prepareMaterial {
    if (self.selfRenderMode == NO) {
        [FlameLogger w:@"[NativeSelfRender] prepareMaterial on legacy native instance: unsupported"];
        return NO;
    }
    if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
        [FlameLogger w:@"[NativeSelfRender] prepareMaterial ignored: destroyed"];
        return NO;
    }
    if (![NSThread isMainThread]) {
        [FlameLogger e:@"[NativeSelfRender] prepareMaterial must be called on the main thread"];
        [self runOnMain:^{
            [self notifyHostError:ERROR_CODE_INVALID_PARAM desc:@"prepareMaterial must be called on the main thread"];
        }];
        return NO;
    }
    if (self.selfRenderState != FlameNativeSelfRenderStateReady) {
        NSString *desc = [NSString stringWithFormat:@"prepareMaterial requires state Ready (current: %@)",
                          [self stateName:self.selfRenderState]];
        [self notifyHostError:ERROR_CODE_INVALID_STATE desc:desc];
        return NO;
    }
    self.preparingMaterial = YES;
    BOOL ok = [(id<FlameNativeSelfRenderAdapterProtocol>)self.adapter prepareMaterial];
    self.preparingMaterial = NO;
    if (ok) {
        // 状态先提交、回调后派发（重入安全）
        [self transitionToState:FlameNativeSelfRenderStateMaterialReady];
        FlameNativeAdMaterial *material = [(id<FlameNativeSelfRenderAdapterProtocol>)self.adapter material];
        [FlameLogger i:@"[NativeSelfRender] material ready"];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            id hostListener = listener;
            if ([hostListener respondsToSelector:@selector(onAdMaterialReady:)]) {
                [(id)hostListener onAdMaterialReady:material];
            }
        }];
    }
    return ok;
}

- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots {
    if (self.selfRenderMode == NO) {
        [FlameLogger w:@"[NativeSelfRender] bindMaterialWithSlots on legacy native instance: unsupported"];
        return NO;
    }
    if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
        [FlameLogger w:@"[NativeSelfRender] bind ignored: destroyed"];
        return NO;
    }
    if (![NSThread isMainThread]) {
        [FlameLogger e:@"[NativeSelfRender] bindMaterialWithSlots must be called on the main thread"];
        [self runOnMain:^{
            [self notifyHostError:ERROR_CODE_INVALID_PARAM desc:@"bindMaterialWithSlots must be called on the main thread"];
        }];
        return NO;
    }
    if (self.selfRenderState != FlameNativeSelfRenderStateMaterialReady) {
        NSString *desc = [NSString stringWithFormat:@"bindMaterialWithSlots requires state MaterialReady (current: %@)",
                          [self stateName:self.selfRenderState]];
        // A 类：状态错位未创建第三方资源；经 onAdRenderFailed 通报（语义与绑定失败一致）
        [self notifyRenderFailed:ERROR_CODE_INVALID_STATE desc:desc];
        return NO;
    }

    // 进入渲染提交阶段（回调前状态已提交）
    [self transitionToState:FlameNativeSelfRenderStateRendering];
    BOOL ok = [(id<FlameNativeSelfRenderAdapterProtocol>)self.adapter bindMaterialWithSlots:slots];
    // 适配器在 bind 内部同步触发 RenderDidCommit / RenderDidFail*（状态已迁移）
    return ok;
}

- (void)notifyRenderFailed:(NSString *)code desc:(NSString *)desc {
    [FlameLogger e:[NSString stringWithFormat:@"[NativeSelfRender] onAdRenderFailed: code=%@ desc=%@", code, desc]];
    [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
        id hostListener = listener;
        if ([hostListener respondsToSelector:@selector(onAdRenderFailed:desc:)]) {
            [(id)hostListener onAdRenderFailed:code desc:desc];
        }
    }];
}

- (void)unbindMaterial {
    if (self.selfRenderMode == NO) {
        return;
    }
    [self runOnMain:^{
        if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
            return;
        }
        if (self.selfRenderState != FlameNativeSelfRenderStateMaterialReady &&
            self.selfRenderState != FlameNativeSelfRenderStateRendering &&
            self.selfRenderState != FlameNativeSelfRenderStateRendered) {
            [FlameLogger w:[NSString stringWithFormat:@"[NativeSelfRender] unbindMaterial no-op: nothing is held (state=%@)",
                            [self stateName:self.selfRenderState]]];
            return;
        }
        [(id<FlameNativeSelfRenderAdapterProtocol>)self.adapter unbindMaterial];
        [self transitionToState:FlameNativeSelfRenderStateReleased];
    }];
}

#pragma mark - FlameNativeSelfRenderEventSink (from TK adapter)

- (void)selfRenderAdapterDidLoad {
    #if DEBUG
    NSLog(@"[FlameSDK][S2Diag] Impl.didLoad entered state=%d thread=%@", (int)self.selfRenderState, [NSThread isMainThread] ? @"main" : @"bg");
    #endif
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateLoading) {
            [FlameLogger w:[NSString stringWithFormat:@"[NativeSelfRender] load callback ignored (state=%@)",
                             [self stateName:self.selfRenderState]]];
            return;
        }
        if (self.deliveredLoadedForCurrentRound) {
            [FlameLogger w:@"[NativeSelfRender] duplicate load callback ignored for current round"];
            return;
        }
        self.deliveredLoadedForCurrentRound = YES;
        [self transitionToState:FlameNativeSelfRenderStateReady];
        [FlameLogger i:@"[NativeSelfRender] onAdLoaded"];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            [listener onAdLoaded];
        }];
    }];
}

- (void)selfRenderAdapterDidFailWithCode:(NSString *)code desc:(NSString *)desc {
    [self runOnMain:^{
        if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
            [FlameLogger w:@"[NativeSelfRender] fail callback dropped: destroyed"];
            return;
        }
        if (self.selfRenderState == FlameNativeSelfRenderStateLoading) {
            [self transitionToState:FlameNativeSelfRenderStateIdle];
            [self notifyHostError:code desc:desc];
            return;
        }
        if (self.preparingMaterial) {
            // 素材准备失败：状态保持 Ready，错误必须上报
            [self notifyHostError:code desc:desc];
            return;
        }
        // 非加载中收到的失败（含成功后的迟到失败）：不覆盖当前状态、不上报宿主
        [FlameLogger w:[NSString stringWithFormat:@"[NativeSelfRender] non-loading failure dropped (state=%@, code=%@)",
                        [self stateName:self.selfRenderState], code]];
    }];
}

- (void)selfRenderAdapterRevenueDidArrive:(FlameAdRevenueInfo *)revenue {
    [self runOnMain:^{
        if (self.selfRenderState == FlameNativeSelfRenderStateDestroyed) {
            [FlameLogger i:@"[NativeSelfRender] revenue dropped: destroyed"];
            return;
        }
        switch (self.selfRenderState) {
            case FlameNativeSelfRenderStateMaterialReady:
            case FlameNativeSelfRenderStateRendering:
            case FlameNativeSelfRenderStateRendered:
                // 真实收益窗口：素材持有期（绑定/渲染/展示期收益都可能先于/晚于 onAdShow 到达）
                break;
            default:
                [FlameLogger i:[NSString stringWithFormat:@"[NativeSelfRender] revenue dropped: no material held (state=%@)",
                              [self stateName:self.selfRenderState]]];
                return;
        }
        [FlameLogger i:[NSString stringWithFormat:@"[NativeSelfRender] onAdRevenue: placement=%@ network=%@ revenue=%@ %@ precision=%@",
                          revenue.placementId, revenue.networkName, revenue.revenue, revenue.currency, revenue.precision]];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            id hostListener = listener;
            if ([hostListener respondsToSelector:@selector(onAdRevenue:)]) {
                [(id)hostListener onAdRevenue:revenue];
            }
        }];
    }];
}


#pragma mark - FlameNativeSelfRenderEventSink（S2 渲染期事件）

- (void)selfRenderAdapterRenderDidCommit {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendering) { return; }
        [self transitionToState:FlameNativeSelfRenderStateRendered];
        [FlameLogger i:@"[NativeSelfRender] onAdRenderSuccess (render committed; exposure awaits SDK callback)"];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            id hostListener = listener;
            if ([hostListener respondsToSelector:@selector(onAdRenderSuccess)]) {
                [(id)hostListener onAdRenderSuccess];
            }
        }];
    }];
}

- (void)selfRenderAdapterRenderDidFailTerminalWithCode:(NSString *)code desc:(NSString *)desc {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendering) { return; }
        [self transitionToState:FlameNativeSelfRenderStateReleased];
        [self notifyRenderFailed:code desc:desc];
    }];
}

- (void)selfRenderAdapterRenderDidFailRecoverableWithCode:(NSString *)code desc:(NSString *)desc {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendering) { return; }
        [self transitionToState:FlameNativeSelfRenderStateMaterialReady];
        [self notifyRenderFailed:code desc:desc];
    }];
}

- (void)selfRenderAdapterDidShowAd {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendered) { return; }
        [FlameLogger i:@"[NativeSelfRender] onAdShow (SDK didShowNativeAdInAdView)"];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            [listener onAdShow];
        }];
    }];
}

- (void)selfRenderAdapterDidClickAd {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendered) { return; }
        [FlameLogger i:@"[NativeSelfRender] onAdClicked"];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            [listener onAdClicked];
        }];
    }];
}

- (void)selfRenderAdapterDidTapClose {
    [self runOnMain:^{
        [self processUnifiedSelfRenderCloseWithSource:@"PLATFORM_CLOSE"];
    }];
}

- (void)selfRenderAdapterUserCloseRequested {
    [self runOnMain:^{
        [self processUnifiedSelfRenderCloseWithSource:@"FLAME_USER_CLOSE"];
    }];
}

/// R2-A-FIX 统一关闭入口：PLATFORM_CLOSE（Taku didTapCloseButtonInAdView）与
/// FLAME_USER_CLOSE（Flame 受管关闭组件真实用户操作）合一；状态校验 + 单次交付去重；
/// 解绑/销毁/视频结束/详情页关闭均不进入本入口（不伪造 onAdClosed）。
- (void)processUnifiedSelfRenderCloseWithSource:(NSString *)source {
    if (self.selfRenderState != FlameNativeSelfRenderStateRendering &&
        self.selfRenderState != FlameNativeSelfRenderStateRendered) {
        [FlameLogger i:[NSString stringWithFormat:@"[NativeSelfRender] close dropped (state=%@, source=%@)",
                      [self stateName:self.selfRenderState], source]];
        return;
    }
    // 状态先提交（Released 具有幂等护栏），回调后派发（恰一次）
    [self transitionToState:FlameNativeSelfRenderStateReleased];
    [FlameLogger i:[NSString stringWithFormat:@"[NativeSelfRender] onAdClosed (source=%@)", source]];
    [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
        [listener onAdClosed];
    }];
}

- (void)selfRenderAdapterVideoStart {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendered) { return; }
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            id hostListener = listener;
            if ([hostListener respondsToSelector:@selector(onAdVideoStart)]) {
                [(id)hostListener onAdVideoStart];
            }
        }];
    }];
}

- (void)selfRenderAdapterVideoEnd {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendered) { return; }
        [FlameLogger i:@"[NativeSelfRender] onAdVideoEnd (not treated as close)"];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            id hostListener = listener;
            if ([hostListener respondsToSelector:@selector(onAdVideoEnd)]) {
                [(id)hostListener onAdVideoEnd];
            }
        }];
    }];
}

- (void)selfRenderAdapterDetailClosed {
    [self runOnMain:^{
        if (self.selfRenderState != FlameNativeSelfRenderStateRendered) { return; }
        [FlameLogger i:@"[NativeSelfRender] onAdDetailClosed (not treated as close)"];
        [self deliverToHostOnMain:^(id<FlameNativeListener> listener) {
            id hostListener = listener;
            if ([hostListener respondsToSelector:@selector(onAdDetailClosed)]) {
                [(id)hostListener onAdDetailClosed];
            }
        }];
    }];
}

@end
