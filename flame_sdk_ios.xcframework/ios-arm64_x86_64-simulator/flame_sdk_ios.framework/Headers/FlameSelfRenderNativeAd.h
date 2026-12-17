//
//  FlameSelfRenderNativeAd.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S1: host self-render native ad capability, layered on top of
//  the existing FlameNativeAd protocol (which stays unchanged).
//

#import <Foundation/Foundation.h>
#import "FlameNativeAd.h"
#import "FlameNativeAdMaterial.h"
#import "FlameNativeAdRenderSlots.h"

NS_ASSUME_NONNULL_BEGIN

/**
 * 宿主自渲染原生广告能力协议（在既有 FlameNativeAd 之上叠加）。
 *
 * S1 已实现：load / isReady / isLoading / prepareMaterial / unbindMaterial /
 *            material / remove / destroy。
 * S2 实现：bindMaterialWithSlots:（插槽绑定与正式渲染）。
 * 明确不支持：showInContainer:（在自渲染实例上调用将回调
 *            onAdError(INVALID_STATE)，不消费任何缓存）。
 *
 * 生命周期（S1 范围）：
 *   Idle --load--> Loading --onAdLoaded--> Ready
 *        --prepareMaterial--> MaterialReady
 *        --unbindMaterial--> Released --load--> Loading ...
 *   任意状态 --destroy--> Destroyed（终态）
 */
NS_SWIFT_NAME(FlameSelfRenderNativeAd)
@protocol FlameSelfRenderNativeAd <FlameNativeAd>

/// 当前素材快照；仅 prepareMaterial 成功后且未释放时非空。
@property (nonatomic, strong, readonly, nullable) FlameNativeAdMaterial *material;

/// 准备素材：消费恰好一条广告位缓存并生成素材快照。
/// 契约：主线程调用；onAdLoaded 之后；成功返回 YES 并回调 onAdMaterialReady
/// （主线程，回调前状态已提交）；失败返回 NO 并回调一次 onAdError。
/// 重复调用（已持有素材）返回 NO + INVALID_STATE，不重复消费。
- (BOOL)prepareMaterial;

/// 释放当前"已消费未渲染"或"已渲染"的素材与所持 Offer（幂等；SDK 无归还
/// 缓存接口，未渲染 Offer 直接作废）。调用后实例回到可 load 复用状态。
/// 不产生 onAdClosed（宿主主动解绑不伪造用户关闭）。
- (void)unbindMaterial;

/// 绑定宿主插槽并提交 Taku 正式渲染（IOS-NATIVE-S2）。
/// 契约：
/// - 主线程；material 就绪后调用；同一素材只能进入一次渲染流程；
/// - YES = 绑定及渲染提交阶段成功（包装视图已挂载到 containerView），
///   不代表广告已产生有效曝光——曝光仅以 onAdShow（SDK
///   didShowNativeAdInAdView 正式回调）为准；
/// - NO = 本次调用未成功。参数/层级类失败（未创建第三方资源）修正插槽后
///   可重新绑定且不再次消费缓存；渲染资源已创建后的失败会释放当前素材
///   与 Offer（实例回 Released），需重新 load；
/// - 异步媒体/图片加载异常不翻转本次返回值：加载失败保持占位，不影响
///   已提交的渲染与点击；迟到回调由渲染轮次上下文失效防护拦截；
/// - 用户关闭由 SDK 关闭组件回调驱动（onAdClosed 恰一次），宿主无需再调
///   destroy 释放已关闭广告；宿主 unbind/destroy 不伪造 onAdClosed；
/// - 失败回调经 onAdRenderFailed:desc:（每次失败恰一次）。
- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots;

@end

NS_ASSUME_NONNULL_END
