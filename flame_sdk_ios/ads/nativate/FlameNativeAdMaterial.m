//
//  FlameNativeAdMaterial.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "FlameNativeAdMaterial.h"
#import "FlameNativeAdMaterial+Internal.h"

@implementation FlameNativeAdMaterial

- (instancetype)initWithRenderType:(FlameNativeRenderType)renderType
                             title:(NSString *)title
                              desc:(NSString *)desc
                           ctaText:(NSString *)ctaText
                        advertiser:(NSString *)advertiser
                         iconImage:(UIImage *)iconImage
                           iconUrl:(NSString *)iconUrl
                         mainImage:(UIImage *)mainImage
                      mainImageUrl:(NSString *)mainImageUrl
                      imageUrlList:(NSArray<NSString *> *)imageUrlList
                     mainImageSize:(CGSize)mainImageSize
                            rating:(NSNumber *)rating
                            source:(NSString *)source
                          hasVideo:(BOOL)hasVideo
                 videoAspectRatio:(CGFloat)videoAspectRatio
                    videoDuration:(NSTimeInterval)videoDuration
                  interactionType:(FlameNativeAdInteractionType)interactionType
                           logoUrl:(NSString *)logoUrl
                     networkFirmId:(NSInteger)networkFirmId
                       networkName:(NSString *)networkName {
    self = [super init];
    if (self) {
        _renderType = renderType;
        _title = [title copy];
        _desc = [desc copy];
        _ctaText = [ctaText copy];
        _advertiser = [advertiser copy];
        _iconImage = iconImage;
        _iconUrl = [iconUrl copy];
        _mainImage = mainImage;
        _mainImageUrl = [mainImageUrl copy];
        _imageUrlList = [imageUrlList copy] ?: @[];
        _mainImageSize = mainImageSize;
        _rating = rating;
        _source = [source copy];
        _hasVideo = hasVideo;
        _videoAspectRatio = videoAspectRatio;
        _videoDuration = videoDuration;
        _interactionType = interactionType;
        _logoUrl = [logoUrl copy];
        _networkFirmId = networkFirmId;
        _networkName = [networkName copy];
    }
    return self;
}

@end
