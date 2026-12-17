//
//  FlameSdk.h
//  FlameSDK
//
//  Created by flame.
//  Copyright © 2026 Flame. All rights reserved.
//
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "FlameCallback.h"

#import "FlameRewardAd.h"
#import "FlameInterstitialAd.h"
#import "FlameSplashAd.h"
#import "FlameBannerAd.h"
#import "FlameNativeAd.h"
#import "FlameSelfRenderNativeAd.h"

/**
 * Flame SDK 核心管理类
 * 采用单例模式，托管所有聚合广告的初始化逻辑
 */
@interface FlameSdk : NSObject

/**
 * 获取单例实例
 */
+ (instancetype)sharedInstance;

/**
 * 初始化 SDK
 * @param appId  Flame 平台的 AppId
 * @param appKey Flame 平台的 AppKey
 */
+ (void)initWithAppId:(NSString *)appId appKey:(NSString *)appKey;

/**
 * 初始化 SDK（带回调）
 * @param appId    Flame 平台的 AppId
 * @param appKey   Flame 平台的 AppKey
 * @param callback 回调
 */
+ (void)initWithAppId:(NSString *)appId appKey:(NSString *)appKey callback:(id<FlameCallback>)callback;


/**
 * 清空缓存
 */
+ (void)clear;

/**
 * 设置是否开启 Debug 模式
 */
+ (void)setDebug:(BOOL)isDebug;

/**
 * 检查 SDK 是否初始化成功
 */
+ (BOOL)isInitialized;

/**
 * 内部校验方法，检查 SDK 是否已初始化成功
 * @return YES 已初始化，NO 未初始化
 */
+ (BOOL)checkInitialization;

/**
 * 获取 SDK 版本号
 */
- (NSString *)getVersion;

/**
 * 创建开屏广告实例
 * @param viewController    视图控制器
 * @param placementId           广告位ID
 * @param listener                  回调函数
 */
+ (id<FlameSplashAd>)createSplashAdWithViewController:(UIViewController *)viewController
                                          placementId:(NSString *)placementId
                                             listener:(id<FlameSplashListener>)listener;
/**
 * 创建激励视频广告实例
 * @param viewController    视图控制器
 * @param placementId           广告位ID
 * @param listener                  回调函数
 */
+ (id<FlameRewardAd>)createRewardAdWithViewController:(UIViewController *)viewController
                                        placementId:(NSString *)placementId
                                           listener:(id<FlameRewardListener>)listener;

/**
 * 创建插屏广告实例
 * @param viewController    视图控制器
 * @param placementId           广告位ID
 * @param listener                  回调函数
 */
+ (id<FlameInterstitialAd>)createInterstitialAdWithViewController:(UIViewController *)viewController
                                                      placementId:(NSString *)placementId
                                                         listener:(id<FlameInterstitialListener>)listener;

/**
 * 创建横幅广告实例（Express 模板渲染模式）
 * @param placementId           广告位ID
 * @param listener                  回调函数
 */
+ (id<FlameBannerAd>)createBannerAdWithPlacementId:(NSString *)placementId
                                          listener:(id<FlameBannerListener>)listener;

/**
 * 创建自渲染横幅广告实例（SelfRender 模式）
 * 创建时即确定渲染模式，无需额外调用 setRenderType
 * @param placementId           广告位ID（需映射到支持横幅尺寸的 TopOn Native 广告位）
 * @param listener                  回调函数
 */
+ (id<FlameBannerAd>)createSelfRenderBannerAdWithPlacementId:(NSString *)placementId
                                                    listener:(id<FlameBannerListener>)listener;

/**
 * 创建原生广告实例
 * @param viewController    视图控制器
 * @param placementId           广告位ID
 * @param listener                  回调函数
 */
+ (id<FlameNativeAd>)createNativeAdWithViewController:(UIViewController *)viewController
                                          placementId:(NSString *)placementId
                                             listener:(id<FlameNativeListener>)listener;

#pragma mark - 宿主自渲染原生广告（IOS-NATIVE-S1）

/**
 * 当前 SDK 是否支持宿主自渲染原生广告。
 * 语义：表示"当前激活的聚合线（pt）具备该能力"——
 * - SDK 初始化成功前返回 NO（聚合线由服务端下发，初始化前无法判定）；
 * - 依赖已激活 Provider；
 * - 不保证任何具体广告位具备自渲染填充能力（取决于后台广告位配置）。
 */
+ (BOOL)isSelfRenderNativeSupported;

/**
 * 创建宿主自渲染原生广告实例（严格自渲染：返回的实例不接受模板物料，
 * 见 FlameSelfRenderNativeAd 协议文档）。
 * 未初始化：同步回调 onAdError(14000) + 返回 nil；
 * 广告位无映射：同步回调 onAdError(14004) + 返回 nil；
 * 当前线不支持（如 TB）：同步回调 onAdError(14003) + 返回 nil（恰好一次）。
 * @param viewController 视图控制器
 * @param placementId    Flame 平台广告位 ID
 * @param listener       回调（FlameNativeListener，新增回调均为 @optional）
 */
+ (nullable id<FlameSelfRenderNativeAd>)createSelfRenderNativeAdWithViewController:(UIViewController *)viewController
                                                                      placementId:(NSString *)placementId
                                                                         listener:(id<FlameNativeListener>)listener;
@end
