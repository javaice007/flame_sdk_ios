//
//  AtNativeSelfRenderRenderContext.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S2: per-bind render context. This object is the
//  ATNativeADDelegate registered in ATNativeADConfiguration, so every render
//  period SDK callback (show/click/close/video/detail/revenue) is attributed
//  at creation time; invalidated contexts drop late callbacks.
//

#import <Foundation/Foundation.h>
#import <AnyThinkSDK/AnyThinkSDK.h>

NS_ASSUME_NONNULL_BEGIN

@class AtNativeAdapter;

/// 一次绑定渲染轮次的上下文（即该轮 ATNativeADConfiguration.delegate）。
@interface AtNativeSelfRenderRenderContext : NSObject <ATNativeADDelegate>

- (instancetype)initWithOwner:(nullable AtNativeAdapter *)owner NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

@property (nonatomic, copy, readonly) NSString *renderId;
@property (nonatomic, assign, readonly) BOOL invalidated;
/// 本轮创建并挂载的 SDK 广告视图（归属校验用；renderer 提交后由 Binder 回填）
@property (nonatomic, weak, nullable) ATNativeADView *adView;

- (void)invalidate;

@end

NS_ASSUME_NONNULL_END
