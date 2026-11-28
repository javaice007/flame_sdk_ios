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

/// 释放当前"已消费未渲染"的素材与所持 Offer（幂等；SDK 无归还缓存接口，
/// 未渲染 Offer 直接作废）。调用后实例回到可 load 复用状态。
- (void)unbindMaterial;

@end

NS_ASSUME_NONNULL_END
