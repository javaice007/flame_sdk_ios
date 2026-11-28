//
//  AtNativeSelfRenderRequestContext.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S1: per-load attribution context. The Taku load delegate is
//  THIS object (one instance per load round), so attribution is bound at
//  request creation time instead of "read current generation at callback
//  time". A round-1 late callback still arrives at round-1's context; the
//  context's invalidated flag drops it (41 report §generation 守卫).
//

#import <Foundation/Foundation.h>
#import <AnyThinkSDK/AnyThinkSDK.h>
#import "FlameNativeSelfRenderAdapterProtocol.h"

NS_ASSUME_NONNULL_BEGIN

@class AtNativeAdapter;
@protocol FlameNativeSelfRenderEventSink;

/// 一次 load 轮次的请求上下文（即该轮注册给 ATAdManager 的 load delegate）。
/// 归属在创建时绑定；invalidate 后任何迟到回调都被丢弃并触发排水。
@interface AtNativeSelfRenderRequestContext : NSObject <ATAdLoadingDelegate>

- (instancetype)initWithGeneration:(NSInteger)generation
                              owner:(nullable AtNativeAdapter *)owner
                              sink:(nullable id<FlameNativeSelfRenderEventSink>)sink NS_DESIGNATED_INITIALIZER;

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

/// 请求身份（诊断）
@property (nonatomic, copy, readonly) NSString *requestId;
/// 创建时绑定的业务代次
@property (nonatomic, assign, readonly) NSInteger generation;
/// 失效标记：YES 后所有 SDK 回调被丢弃
@property (nonatomic, assign, readonly) BOOL invalidated;

/// 失效本轮上下文（幂等）。失效后首个回调触发从 owner 的排水。
- (void)invalidate;

@end

NS_ASSUME_NONNULL_END
