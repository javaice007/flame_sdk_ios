//
//  FlameNativeAdRenderSlots.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "FlameNativeAdRenderSlots.h"
#import "FlameNativeAdRenderSlots+Validation.h"

@implementation FlameNativeAdRenderSlots

#pragma mark - NSCopying（S3）

- (instancetype)copyWithZone:(NSZone *)zone {
    FlameNativeAdRenderSlots *copied = [[[self class] allocWithZone:zone] init];
    copied.containerView = self.containerView;
    copied.adRootView = self.adRootView;
    copied.mediaSlotView = self.mediaSlotView;
    copied.titleLabel = self.titleLabel;
    copied.descLabel = self.descLabel;
    copied.ctaLabel = self.ctaLabel;
    copied.advertiserLabel = self.advertiserLabel;
    copied.ratingLabel = self.ratingLabel;
    copied.iconImageView = self.iconImageView;
    copied.mainImageView = self.mainImageView;
    copied.multiImageViews = self.multiImageViews;
    copied.dislikeButton = self.dislikeButton;
    copied.adMarkSlotView = self.adMarkSlotView;
    copied.logoFrame = self.logoFrame;
    copied.clickableViews = self.clickableViews;
    return copied;
}
@end
