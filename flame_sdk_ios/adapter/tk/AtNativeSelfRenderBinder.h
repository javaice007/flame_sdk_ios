//
//  AtNativeSelfRenderBinder.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S2: one-shot binder that turns a prepared offer + host slots
//  into a committed Taku self-render view. TK-only ("At" prefix keeps it out
//  of TB builds). One instance per bind attempt; never re-consumes offers.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AnyThinkSDK/AnyThinkSDK.h>
#import "FlameNativeAdRenderSlots.h"

NS_ASSUME_NONNULL_BEGIN

/// 纯校验结果（A 类失败：未创建任何第三方资源，可修正后重绑）
typedef NS_ENUM(NSInteger, AtNativeBindValidationError) {
    AtNativeBindValidationOk = 0,
    AtNativeBindValidationNilSlots = 1,
    AtNativeBindValidationMissingContainer = 2,
    AtNativeBindValidationMissingAdRoot = 3,
    AtNativeBindValidationRootEqualsContainer = 4,
    AtNativeBindValidationZeroSizeRoot = 5,
    AtNativeBindValidationSlotOutsideRoot = 6,
    AtNativeBindValidationClickableOutsideRoot = 7,
    AtNativeBindValidationRootAlreadyBound = 8,
} NS_SWIFT_NAME(AtNativeBindValidationError);

@interface AtNativeSelfRenderBinder : NSObject

/// 纯层级校验（无第三方副作用；A 类失败判定）。
/// adRootAlreadyMounted：宿主根视图已被其他绑定持有（由适配器登记表判断）。
/// @return AtNativeBindValidationOk 或首个失败项。
+ (AtNativeBindValidationError)validateRuntimeHierarchy:(nullable FlameNativeAdRenderSlots *)slots
                                  adRootAlreadyMounted:(BOOL)adRootAlreadyMounted;

+ (nullable NSString *)validationDescription:(AtNativeBindValidationError)result;

/// 初始化（不产生第三方对象；renderId 供诊断与归属）。
/// @param offer        适配器已持有的 Offer（Binder 不得另行获取）
/// @param placementID  Taku 广告位 ID
/// @param rootVC       展示根控制器（落地页用）
/// @param boundRoots   适配器维护的"已挂载宿主根视图"集合（weak 集合语义由适配器实现）
- (instancetype)initWithSlots:(FlameNativeAdRenderSlots *)slots
                        offer:(ATNativeAdOffer *)offer
                  placementID:(NSString *)placementID
           rootViewController:(nullable UIViewController *)rootVC
                renderDelegate:(nullable id<ATNativeADDelegate>)renderDelegate
                     renderId:(NSString *)renderId
              boundRootTester:(BOOL (^)(UIView *rootView))boundRootTester;

/// 执行绑定、素材/图片/媒体绑定、点击注册、渲染提交与挂载。
/// YES = 已提交并挂载；NO = 失败（已完成资源清理）。
/// @param isTerminalFailure out：YES = B 类失败（Slot 布局类可修正重绑；Offer 作废类= B 类）
- (BOOL)bindWithTerminalFailureOut:(nullable BOOL *)isTerminalFailure;
/// R2-A-FIX：Flame 受管关闭交互。用户点击宿主注册的关闭组件时由 Binder 捕获，
/// 经 userCloseHandler 上抛至适配器 → Impl 统一关闭入口（FLAME_USER_CLOSE）。
/// 竞争处理：第三方（Taku/网络层）注册在同一关闭组件及广告视图上的 tap 手势
/// 通过 requireGestureRecognizerToFail: 指向 Flame 手势（官方公共仲裁 API，
/// 不移除第三方手势）；Flame 手势在 teardown/unbind 时准确移除。
@property (nonatomic, copy, nullable) void (^userCloseHandler)(void);



/// 包装视图（已挂载到 containerView；含默认"广告"字样兜底）
@property (nonatomic, strong, readonly) UIView *wrapperView;
/// SDK 管理媒体视图（getMediaView 结果；可能为 nil）——曝光追踪挂在它上面，
/// prepareInfo.mediaView 必须绑定它（官方《自渲染广告注意事项》）
@property (nonatomic, strong, readonly, nullable) UIView *sdkMediaView;

/// 解绑清理：移除包装视图、destroyNative（恰一次）、失效迟到回调。幂等。
- (void)teardown;

@end

NS_ASSUME_NONNULL_END
