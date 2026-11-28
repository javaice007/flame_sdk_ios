//
//  FlameNativeAdMaterial+Internal.h
//  flame_sdk_ios
//
//  Internal initializer for FlameNativeAdMaterial.
//  NOT a public header — must not be added to flame_sdk_ios.h / publicHeaders.
//

#import "FlameNativeAdMaterial.h"

NS_ASSUME_NONNULL_BEGIN

@interface FlameNativeAdMaterial (Internal)

/// 指定初始化器（SDK 内部使用）。所有参数即对外只读属性的初值。
- (instancetype)initWithRenderType:(FlameNativeRenderType)renderType
                             title:(nullable NSString *)title
                              desc:(nullable NSString *)desc
                           ctaText:(nullable NSString *)ctaText
                        advertiser:(nullable NSString *)advertiser
                         iconImage:(nullable UIImage *)iconImage
                           iconUrl:(nullable NSString *)iconUrl
                         mainImage:(nullable UIImage *)mainImage
                      mainImageUrl:(nullable NSString *)mainImageUrl
                      imageUrlList:(NSArray<NSString *> *)imageUrlList
                     mainImageSize:(CGSize)mainImageSize
                            rating:(nullable NSNumber *)rating
                            source:(nullable NSString *)source
                          hasVideo:(BOOL)hasVideo
                 videoAspectRatio:(CGFloat)videoAspectRatio
                    videoDuration:(NSTimeInterval)videoDuration
                  interactionType:(FlameNativeAdInteractionType)interactionType
                           logoUrl:(nullable NSString *)logoUrl
                     networkFirmId:(NSInteger)networkFirmId
                        networkName:(nullable NSString *)networkName;

@end

NS_ASSUME_NONNULL_END
