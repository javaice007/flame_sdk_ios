//
//  FlameNativeSelfRenderAdapterProtocol.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S1: internal capability protocol + event sink between the
//  common layer (FlameNativeAdImpl / FlameSdk) and TK adapter.
//  Internal header — must not import AnyThink/WindMill, must not be public.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "FlameNativeAdapterProtocol.h"
#import "FlameSelfRenderNativeAd.h"
#import "FlameAdRevenueInfo.h"

NS_ASSUME_NONNULL_BEGIN

/// 事件归集（TK 适配器 → 公共层 Impl）。适配器负责 SDK 级回调归属，
/// 本协议回调只交付有效事件；Impl 负责业务状态机与宿主派发。
NS_SWIFT_NAME(FlameNativeSelfRenderEventSink)
@protocol FlameNativeSelfRenderEventSink <NSObject>
/// 当前请求轮次加载成功（适配器已按请求上下文去重，每轮至多一次）
- (void)selfRenderAdapterDidLoad;
/// 加载或素材准备失败（code 为公开错误码常量；主线程交付由 Impl 保证）
- (void)selfRenderAdapterDidFailWithCode:(NSString *)code desc:(NSString *)desc;
/// 归属明确的收益事件（归属契约见 41 报告 §收益归属）
- (void)selfRenderAdapterRevenueDidArrive:(FlameAdRevenueInfo *)revenue;
@end

/**
 * 平台自渲染能力协议（内部）。
 * TK：AtNativeAdapter 实现；TB：FlameTBProvider 工厂返回 nil（不做任何
 * ToBid 对象创建与请求），14003 由 FlameSdk 统一回调（保证恰好一次）。
 */
NS_SWIFT_NAME(FlameNativeSelfRenderAdapterProtocol)
@protocol FlameNativeSelfRenderAdapterProtocol <FlameNativeAdapterProtocol>

/// 事件归集口（自渲染模式必设；旧路径不使用）
@property (nonatomic, weak, nullable) id<FlameNativeSelfRenderEventSink> selfRenderSink;

/// 当前素材快照；未准备或已释放时为 nil
@property (nonatomic, strong, readonly, nullable) FlameNativeAdMaterial *material;

/// 消费一条缓存并生成素材快照（严格自渲染：模板/未知物料拒绝并释放 Offer）
- (BOOL)prepareMaterial;

/// 释放已消费未渲染的 Offer 与素材快照（幂等）
- (void)unbindMaterial;

@end

NS_ASSUME_NONNULL_END
