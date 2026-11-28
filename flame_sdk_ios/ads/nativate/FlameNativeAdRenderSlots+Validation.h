//
//  FlameNativeAdRenderSlots+Validation.h
//  flame_sdk_ios
//
//  Internal validation helper for FlameNativeAdRenderSlots.
//  Contract frozen in S1; enforcement lands with the S2 binder.
//

#import "FlameNativeAdRenderSlots.h"

NS_ASSUME_NONNULL_BEGIN

/// 插槽校验结果码（S2 绑定期据此拒绝绑定；S1 冻结契约并单测）
typedef NS_ENUM(NSInteger, FlameNativeAdSlotValidationError) {
    FlameNativeAdSlotValidationOk = 0,
    FlameNativeAdSlotValidationNilSlots = 1,
    FlameNativeAdSlotValidationMissingContainerView = 2,
    FlameNativeAdSlotValidationMissingAdRootView = 3,
    FlameNativeAdSlotValidationMissingDislikeButton = 4,
    FlameNativeAdSlotValidationEmptyClickables = 6,
    FlameNativeAdSlotValidationIllegalClickableView = 7,
    FlameNativeAdSlotValidationMissingMediaSlotWhenRequired = 8,
} NS_SWIFT_NAME(FlameNativeAdSlotValidationError);

@interface FlameNativeAdRenderSlots (Validation)

/// 纯校验（不依赖真实渲染）。mediaRequired=YES 时额外检查 mediaSlotView。
/// @return FlameNativeAdSlotValidationOk 或首个失败项。
+ (FlameNativeAdSlotValidationError)validateForBinding:(nullable FlameNativeAdRenderSlots *)slots
                                         mediaRequired:(BOOL)mediaRequired;

/// 校验失败时的可诊断描述（诊断用，不含敏感信息）。
+ (nullable NSString *)validationFailureDescription:(FlameNativeAdSlotValidationError)result;

@end

NS_ASSUME_NONNULL_END
