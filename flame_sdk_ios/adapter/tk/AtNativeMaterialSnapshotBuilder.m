//
//  AtNativeMaterialSnapshotBuilder.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "AtNativeMaterialSnapshotBuilder.h"
#import "FlameNativeAdMaterial+Internal.h"

@implementation AtNativeMaterialSnapshotBuilder

+ (nullable FlameNativeAdMaterial *)snapshotFromMaterial:(id<ATNativeMaterialProtocol>)material
                                                  firmId:(NSInteger)firmId
                                                firmName:(NSString *)firmName {
    if (material == nil) {
        return nil;
    }
    // 平台无关交互类型映射（显式 switch，未知一律 Other/Unknown，不依赖数值）
    FlameNativeAdInteractionType interaction = FlameNativeAdInteractionTypeUnknown;
    switch (material.interactionType) {
        case ATNativeAdInteractionTypeUnknown:      interaction = FlameNativeAdInteractionTypeUnknown; break;
        case ATNativeAdInteractionTypeNone:         interaction = FlameNativeAdInteractionTypeNone; break;
        case ATNativeAdInteractionTypeURL:          interaction = FlameNativeAdInteractionTypeOpenURL; break;
        case ATNativeAdInteractionTypePage:         interaction = FlameNativeAdInteractionTypeInAppPage; break;
        case ATNativeAdInteractionTypeDownload:     interaction = FlameNativeAdInteractionTypeDownload; break;
        case ATNativeAdInteractionTypePhone:        interaction = FlameNativeAdInteractionTypeDial; break;
        case ATNativeAdInteractionTypeMessage:      interaction = FlameNativeAdInteractionTypeSMS; break;
        case ATNativeAdInteractionTypeEmail:        interaction = FlameNativeAdInteractionTypeEmail; break;
        case ATNativeAdInteractionTypeVideoAdDetail: interaction = FlameNativeAdInteractionTypeVideoDetail; break;
        case ATNativeAdInteractionTypeWechat:       interaction = FlameNativeAdInteractionTypeWechat; break;
        default:                                    interaction = FlameNativeAdInteractionTypeOther; break;
    }
    BOOL hasVideo = material.isVideoContents || material.videoUrl.length > 0;
    return [[FlameNativeAdMaterial alloc] initWithRenderType:FlameNativeRenderTypeSelfRender
                                                        title:material.title
                                                         desc:material.mainText
                                                      ctaText:material.ctaText
                                                   advertiser:material.advertiser
                                                    iconImage:material.icon
                                                      iconUrl:material.iconUrl
                                                    mainImage:material.mainImage
                                                 mainImageUrl:material.imageUrl
                                                 imageUrlList:material.imageList ?: @[]
                                                mainImageSize:CGSizeMake(material.mainImageWidth, material.mainImageHeight)
                                                       rating:material.rating
                                                       source:material.source
                                                     hasVideo:hasVideo
                                            videoAspectRatio:material.videoAspectRatio
                                               videoDuration:material.videoDuration
                                             interactionType:interaction
                                                      logoUrl:material.logoUrl
                                                networkFirmId:firmId
                                                  networkName:firmName];
}

@end
