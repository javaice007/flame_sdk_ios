//
//  FlameNativeAdRenderSlots+Validation.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "FlameNativeAdRenderSlots+Validation.h"

@implementation FlameNativeAdRenderSlots (Validation)

+ (FlameNativeAdSlotValidationError)validateForBinding:(FlameNativeAdRenderSlots *)slots
                                         mediaRequired:(BOOL)mediaRequired {
    if (slots == nil) {
        return FlameNativeAdSlotValidationNilSlots;
    }
    if (slots.containerView == nil) {
        return FlameNativeAdSlotValidationMissingContainerView;
    }
    if (slots.adRootView == nil) {
        return FlameNativeAdSlotValidationMissingAdRootView;
    }
    if (slots.dislikeButton == nil) {
        return FlameNativeAdSlotValidationMissingDislikeButton;
    }

    // 非法点击区集合：容器、广告根视图、关闭按钮、媒体插槽、组图视图
    NSMutableSet<UIView *> *illegal = [NSMutableSet set];
    if (slots.containerView != nil) {
        [illegal addObject:slots.containerView];
    }
    if (slots.adRootView != nil) {
        [illegal addObject:slots.adRootView];
    }
    if (slots.dislikeButton != nil) {
        [illegal addObject:slots.dislikeButton];
    }
    if (slots.mediaSlotView != nil) {
        [illegal addObject:slots.mediaSlotView];
    }
    for (UIImageView *v in slots.multiImageViews) {
        if (v != nil) {
            [illegal addObject:v];
    }
    }

    // 点击区过滤：nil 条目忽略；非法条目忽略（契约：明确拒绝而非自动兜底）
    BOOL hasValidClickable = NO;
    for (UIView *v in slots.clickableViews) {
        if (v == nil) {
            continue;
        }
        if ([illegal containsObject:v]) {
            continue;
        }
        hasValidClickable = YES;
        break;
    }
    if (!hasValidClickable) {
        return FlameNativeAdSlotValidationEmptyClickables;
    }
    if (mediaRequired && slots.mediaSlotView == nil) {
        return FlameNativeAdSlotValidationMissingMediaSlotWhenRequired;
    }
    return FlameNativeAdSlotValidationOk;
}

+ (nullable NSString *)validationFailureDescription:(FlameNativeAdSlotValidationError)result {
    switch (result) {
        case FlameNativeAdSlotValidationNilSlots:
            return @"slots is nil";
        case FlameNativeAdSlotValidationMissingContainerView:
            return @"containerView is required";
        case FlameNativeAdSlotValidationMissingAdRootView:
            return @"adRootView is required";
        case FlameNativeAdSlotValidationMissingDislikeButton:
            return @"dislikeButton is required (compliance: one-tap close)";
        case FlameNativeAdSlotValidationEmptyClickables:
            return @"clickableViews must contain at least one legal business view (no auto fallback)";
        case FlameNativeAdSlotValidationIllegalClickableView:
            return @"clickableViews contains an illegal view (container/adRoot/media/close are not clickable slots)";
        case FlameNativeAdSlotValidationMissingMediaSlotWhenRequired:
            return @"mediaSlotView is required because this offer provides an SDK media view";
        case FlameNativeAdSlotValidationOk:
            return nil;
    }
}

@end
