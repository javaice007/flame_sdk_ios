//
//  SelfRenderTestSupport.h
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S1: deterministic fakes for the host self-render tests.
//  Fakes live only in the test bundle and never enter the SDK product.
//

#import <UIKit/UIKit.h>
#import <flame_sdk_ios/flame_sdk_ios.h>
#import "FlameAdRevenueInfo.h"  // REV：已转内部头，经测试目标 HEADER_SEARCH_PATHS 解析

NS_ASSUME_NONNULL_BEGIN

// —— 仓内内部类型的本地声明（仅测试用；与实现按选择器匹配） ——

@class FlameNativeAdImpl;
@protocol FlameNativeSelfRenderEventSink;

@protocol FlameNativeSelfRenderAdapterProtocol <NSObject>
- (void)loadWithUserId:(NSString *)userId userCustomData:(NSString *)userCustomData width:(CGFloat)width height:(CGFloat)height;
- (void)loadWithWidth:(CGFloat)width height:(CGFloat)height;
- (BOOL)isLoading;
- (BOOL)isReady;
- (void)showInContainer:(UIView *)container;
- (void)setRenderType:(NSInteger)renderType;
- (void)remove;
- (void)destroy;
@property (nonatomic, weak, nullable) id<FlameNativeSelfRenderEventSink> selfRenderSink;
@property (nonatomic, strong, readonly, nullable) FlameNativeAdMaterial *material;
- (BOOL)prepareMaterial;
- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots;
- (void)unbindMaterial;
@end

@protocol FlameNativeSelfRenderEventSink <NSObject>
- (void)selfRenderAdapterDidLoad;
- (void)selfRenderAdapterDidFailWithCode:(NSString *)code desc:(NSString *)desc;
- (void)selfRenderAdapterRevenueDidArrive:(FlameAdRevenueInfo *)revenue;
- (void)selfRenderAdapterRenderDidCommit;
- (void)selfRenderAdapterRenderDidFailTerminalWithCode:(NSString *)code desc:(NSString *)desc;
- (void)selfRenderAdapterRenderDidFailRecoverableWithCode:(NSString *)code desc:(NSString *)desc;
- (void)selfRenderAdapterDidShowAd;
- (void)selfRenderAdapterDidClickAd;
- (void)selfRenderAdapterDidTapClose;
- (void)selfRenderAdapterUserCloseRequested;
- (void)selfRenderAdapterVideoStart;
- (void)selfRenderAdapterVideoEnd;
- (void)selfRenderAdapterDetailClosed;
@end

@interface FlameNativeAdImpl : NSObject
- (instancetype)initWithViewController:(UIViewController *)viewController
                    flamePlacementId:(NSString *)flamePlacementId
                         placementId:(NSString *)placementId
                            listener:(id<FlameNativeListener>)listener
                             adapter:(id<FlameNativeSelfRenderAdapterProtocol>)adapter;
- (instancetype)initWithViewController:(UIViewController *)viewController
                           placementId:(NSString *)placementId
                              listener:(id<FlameNativeListener>)listener
                               adapter:(nullable id)adapter;
- (void)loadWithWidth:(CGFloat)width height:(CGFloat)height;
- (void)loadWithUserId:(NSString *)userId userCustomData:(NSString *)userCustomData width:(CGFloat)width height:(CGFloat)height;
- (BOOL)isLoading;
- (BOOL)isReady;
- (void)showInContainer:(id)container;
- (void)setRenderType:(NSInteger)renderType;
- (void)remove;
- (void)destroy;
- (BOOL)prepareMaterial;
- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots;
- (void)unbindMaterial;
- (nullable FlameNativeAdMaterial *)material;
@end

@protocol FlameNativeAdapterProtocolLocal <NSObject>
- (void)loadWithUserId:(NSString *)userId userCustomData:(NSString *)userCustomData width:(CGFloat)width height:(CGFloat)height;
- (void)loadWithWidth:(CGFloat)width height:(CGFloat)height;
- (BOOL)isLoading;
- (BOOL)isReady;
- (void)showInContainer:(UIView *)container;
- (void)setRenderType:(NSInteger)renderType;
- (void)remove;
- (void)destroy;
@end

// —— 内部治理类的本地声明（KVC 注入测试状态） ——

@interface FlameConfigManager : NSObject
+ (instancetype)sharedInstance;
@end

@interface FlameMediationRouter : NSObject
+ (instancetype)sharedRouter;
- (void)activateProvider:(id)provider;
- (nullable id)currentProvider;
- (void)clear;
@end

@interface FlameMediationRegistry : NSObject
+ (instancetype)sharedRegistry;
- (nullable id)providerForPlatformCode:(NSString *)platformCode;
@end

@interface FlameAppEntity : NSObject
@property (nonatomic, copy) NSString *pt;
@property (nonatomic, copy) NSString *aId;
@property (nonatomic, copy) NSString *aKey;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *pIds;
@end

// —— 伪素材（Taku 物料协议的本地声明 + 全字段可编程实现） ——

@interface FakeTakuNativeMaterial : NSObject
@property (nonatomic, strong, nullable) UIView *templateView;
@property (nonatomic, assign) CGFloat nativeExpressAdViewWidth;
@property (nonatomic, assign) CGFloat nativeExpressAdViewHeight;
@property (nonatomic, strong, nullable) NSString *advertiser;
@property (nonatomic, strong, nullable) NSString *title;
@property (nonatomic, strong, nullable) NSString *mainText;
@property (nonatomic, strong, nullable) NSString *ctaText;
@property (nonatomic, strong, nullable) UIImage *icon;
@property (nonatomic, strong, nullable) UIImage *mainImage;
@property (nonatomic, strong, nullable) UIImage *logo;
@property (nonatomic, strong, nullable) NSDictionary *logoSet;
@property (nonatomic, strong, nullable) UIView *logoView;
@property (nonatomic, strong, nullable) NSString *logoUrl;
@property (nonatomic, strong, nullable) NSString *videoUrl;
@property (nonatomic, strong, nullable) NSString *iconUrl;
@property (nonatomic, strong, nullable) NSString *imageUrl;
@property (nonatomic, assign) CGFloat mainImageWidth;
@property (nonatomic, assign) CGFloat mainImageHeight;
@property (nonatomic, strong, nullable) UIView *mediaView;
@property (nonatomic, strong, nullable) NSArray<NSString *> *imageList;
@property (nonatomic, assign) CGFloat videoDuration;
@property (nonatomic, assign) CGFloat videoAspectRatio;
@property (nonatomic, assign) NSInteger interactionType;
@property (nonatomic, strong, nullable) NSDictionary *mediaExt;
@property (nonatomic, copy, nullable) NSString *source;
@property (nonatomic, strong, nullable) NSNumber *rating;
@property (nonatomic, assign) NSInteger commentNum;
@property (nonatomic, strong, nullable) NSString *appSize;
@property (nonatomic, strong, nullable) NSString *appPrice;
@property (nonatomic, strong, nullable) NSString *domain;
@property (nonatomic, strong, nullable) NSString *warning;
@property (nonatomic, assign) BOOL isExpressAd;
@property (nonatomic, assign) BOOL isVideoMuted;
@property (nonatomic, assign) BOOL isVideoContents;
@property (nonatomic, assign) NSInteger nativeAdRenderType;
@property (nonatomic, assign) NSInteger nativeMaterialFormat;
@property (nonatomic, assign) NSInteger nativeAdType;
@end

// —— 伪自渲染适配器（记录调用、可编程驱动 sink 事件） ——

@interface FakeSelfRenderAdapter : NSObject <FlameNativeSelfRenderAdapterProtocol>
@property (nonatomic, assign) NSInteger loadCount;
@property (nonatomic, assign) NSInteger prepareCount;
@property (nonatomic, assign) NSInteger unbindCount;
@property (nonatomic, assign) NSInteger destroyCount;
@property (nonatomic, assign) NSInteger bindCount;
@property (nonatomic, assign) NSInteger teardownRenderRoundCount;
@property (nonatomic, copy, nullable) FlameNativeAdRenderSlots *lastSlots;
@property (nonatomic, copy, nullable) NSString *bindFailureCode;        // 非 nil = bind 返回 NO
@property (nonatomic, assign) BOOL bindTerminalFailure;                  // B 类
@property (nonatomic, strong, nullable) FlameNativeAdMaterial *materialToReturn;
@property (nonatomic, copy, nullable) NSString *prepareFailureCode;
@property (nonatomic, copy, nullable) NSString *prepareFailureDesc;
- (void)emitDidLoad;
- (void)emitLoadFailureWithCode:(NSString *)code desc:(NSString *)desc;
- (void)emitRevenue:(FlameAdRevenueInfo *)revenue;
- (void)emitRenderCommit;
- (void)emitRenderFailRecoverableWithCode:(NSString *)code desc:(NSString *)desc;
- (void)emitRenderFailTerminalWithCode:(NSString *)code desc:(NSString *)desc;
- (void)emitShow;
- (void)emitClick;
- (void)emitClose;
- (void)emitUserClose;
- (void)emitVideoStart;
- (void)emitVideoEnd;
- (void)emitDetailClosed;
@end

// —— 伪宿主 Listener（记录事件 + 线程） ——

@interface FakeSelfRenderListener : NSObject <FlameNativeListener>
@property (nonatomic, assign) NSInteger loadedCount;
@property (nonatomic, assign) NSInteger errorCount;
@property (nonatomic, copy, nullable) NSString *lastErrorCode;
@property (nonatomic, copy, nullable) NSString *lastErrorDesc;
@property (nonatomic, assign) NSInteger materialReadyCount;
@property (nonatomic, strong, nullable) FlameNativeAdMaterial *lastMaterial;
@property (nonatomic, assign) NSInteger showCount;
@property (nonatomic, assign) NSInteger clickedCount;
@property (nonatomic, assign) NSInteger closedCount;
@property (nonatomic, assign) NSInteger revenueCount;
@property (nonatomic, strong, nullable) FlameAdRevenueInfo *lastRevenue;
@property (nonatomic, assign) NSInteger renderSuccessCount;
@property (nonatomic, assign) NSInteger renderFailCount;
@property (nonatomic, assign) NSInteger videoStartCount;
@property (nonatomic, assign) NSInteger videoEndCount;
@property (nonatomic, assign) NSInteger detailClosedCount;
/// 最近一次事件是否全部在主线程交付（任一非主线程即 NO）
@property (nonatomic, assign) BOOL allEventsOnMainThread;
/// 测试钩子：素材就绪回调内同步执行（重入测试用）
@property (nonatomic, copy, nullable) void (^onMaterialReady)(void);
/// 测试钩子：错误回调内同步执行
@property (nonatomic, copy, nullable) void (^onError)(void);
@end

// —— 测试素材构造（内部 init 的 NSInvocation 封装） ——

FlameNativeAdMaterial *SelfRenderTestMaterial(void);

/// 构造一个确定性的测试收益对象（经内部 init 的 NSInvocation 封装）
FlameAdRevenueInfo *SelfRenderTestRevenue(NSString *revenueString);

NS_ASSUME_NONNULL_END
