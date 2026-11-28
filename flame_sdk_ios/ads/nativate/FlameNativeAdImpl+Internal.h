//
//  FlameNativeAdImpl+Internal.h
//  flame_sdk_ios
//
//  Internal surface of FlameNativeAdImpl for the host self-render path.
//  Not a public header.
//

#import "FlameNativeAdImpl.h"
#import "FlameSelfRenderNativeAd.h"
#import "FlameNativeSelfRenderAdapterProtocol.h"

NS_ASSUME_NONNULL_BEGIN

/// 自渲染实例的业务状态机（S1 六态；S2 预留 Rendering/Rendered）。
typedef NS_ENUM(NSInteger, FlameNativeSelfRenderState) {
    FlameNativeSelfRenderStateIdle = 0,
    FlameNativeSelfRenderStateLoading,
    FlameNativeSelfRenderStateReady,
    FlameNativeSelfRenderStateMaterialReady,
    FlameNativeSelfRenderStateRendering,   // S2：绑定/渲染提交进行中
    FlameNativeSelfRenderStateRendered,    // S2：渲染提交成功、包装视图已挂载
    FlameNativeSelfRenderStateReleased,
    FlameNativeSelfRenderStateDestroyed,
} NS_SWIFT_NAME(FlameNativeSelfRenderState);

@interface FlameNativeAdImpl (SelfRenderInternal)

/// 自渲染模式专用初始化器（FlameSdk 自渲染工厂专用；旧工厂继续用既有 init）。
- (instancetype)initWithViewController:(UIViewController *)viewController
                      flamePlacementId:(NSString *)flamePlacementId
                           placementId:(NSString *)placementId
                              listener:(nullable id<FlameNativeListener>)listener
                               adapter:(id<FlameNativeSelfRenderAdapterProtocol>)adapter;

/// 当前业务状态（诊断用；状态写入统一走 transitionToState:）。
@property (nonatomic, assign, readonly) FlameNativeSelfRenderState selfRenderState;

@end

NS_ASSUME_NONNULL_END
