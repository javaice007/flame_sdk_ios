//
//  AtNativeAdapter.h
//  flame_sdk_ios
//
//  Created by Flame on 2026/1/23.
//  IOS-NATIVE-S1: + host self-render mode (strict material preparation,
//  per-request attribution contexts), + D2 legacy resource hardening
//  (destroyNative once, adView ownership checks). Legacy callback semantics
//  are unchanged.
//

// TK 平台源码：TB 构建变体按 At*.* 整文件排除
#import <Foundation/Foundation.h>
#import <AnyThinkSDK/AnyThinkSDK.h>
#import "FlameNativeAdapterProtocol.h"
#import "FlameNativeAd.h"
#import "FlameNativeSelfRenderAdapterProtocol.h"
#import "FlameNativeAdRenderSlots.h"

@class AtNativeSelfRenderRequestContext;
@class AtNativeSelfRenderRenderContext;
@class AtNativeSelfRenderBinder;

NS_ASSUME_NONNULL_BEGIN

@interface AtNativeAdapter : NSObject<FlameNativeAdapterProtocol, FlameNativeSelfRenderAdapterProtocol, ATNativeADDelegate>

@property (nonatomic, weak) UIViewController *viewController;
@property (nonatomic, strong) NSMutableDictionary *localExtra;
@property (nonatomic, copy) NSString *atPlacementId;
/// Flame 平台广告位 ID（自渲染工厂传入；收益事件归属/诊断用）
@property (nonatomic, copy, nullable) NSString *flamePlacementId;
@property (nonatomic, weak) id<FlameNativeListener> listener;
// 强引用当前正在展示的视图，用于状态管理；可能是广告视图本身，也可能是其包装容器
@property (nonatomic, strong) UIView *currentAdView;
// 记录 load 阶段传入的尺寸，show 阶段复用，保证加载与展示一致
@property (nonatomic, assign) CGSize requestedAdSize;
// 调用端设置的首选渲染方式，默认自渲染
@property (nonatomic, assign) FlameNativeRenderType renderType;
// ✅ cachedOffer已移除：offer在showInContainer时才获取，避免浪费缓存

- (instancetype)initWithViewController:(UIViewController *)viewController
                         atPlacementId:(NSString *)atPlacementId
                              listener:(id<FlameNativeListener>)listener;

#pragma mark - 自渲染模式（FlameNativeSelfRenderAdapterProtocol）

/// 事件归集口（自渲染模式由 Impl 设置；旧路径不使用）。
/// 置位时同步打开适配器自渲染 load 路径（delegate=请求上下文）。
@property (nonatomic, weak, nullable) id<FlameNativeSelfRenderEventSink> selfRenderSink;
/// 自渲染 load 路径开关（selfRenderSink 置位时自动 YES；也可由工厂显式置位）
@property (nonatomic, assign) BOOL selfRenderMode;
/// 当前素材快照；未准备或已释放时为 nil
@property (nonatomic, strong, readonly, nullable) FlameNativeAdMaterial *material;

- (BOOL)prepareMaterial;
- (void)unbindMaterial;

#pragma mark - 请求上下文回调入口（供 AtNativeSelfRenderRequestContext 调用）

/// 上下文失效后的排水（从持有集合移除）
- (void)adapterDrainContext:(AtNativeSelfRenderRequestContext *)context;
/// 上下文转发的加载成功（适配器负责 per-round 去重后转 sink）
- (void)adapterContext:(AtNativeSelfRenderRequestContext *)context didFinishLoadingADWithPlacementID:(NSString *)placementID;
/// 上下文转发的加载失败
- (void)adapterContext:(AtNativeSelfRenderRequestContext *)context didFailToLoadADWithPlacementID:(NSString *)placementID error:(NSError *)error;
/// 上下文转发的收益（归属校验在适配器内完成）
- (void)adapterContext:(AtNativeSelfRenderRequestContext *)context revenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra;

#pragma mark - 渲染轮次上下文回调入口（供 AtNativeSelfRenderRenderContext 调用）

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context didShowAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra;
- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context didClickAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra;
- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context didTapCloseAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra;
- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context videoStartAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra;
- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context videoEndAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra;
- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context detailClosedAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra;
- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context revenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra;

@end

NS_ASSUME_NONNULL_END
