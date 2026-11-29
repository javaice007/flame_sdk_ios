//
//  FlameNativeAdMaterial.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S1: immutable snapshot of a native (self-render) ad material.
//  Value object only — it holds no ATNativeAdOffer / Taku internal object,
//  no media view and no ad instance, so a host retaining it can never keep
//  a consumed Taku offer alive (see 41 report §素材模型独立性).
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "FlameNativeAd.h"

NS_ASSUME_NONNULL_BEGIN

/**
 * 平台无关的原生广告交互类型。
 * 语义与 Taku ATNativeAdInteractionType 对齐，但数值由 Flame 自行定义；
 * 由 TK 适配器显式映射，未知类型一律映射为 Unknown（不依赖第三方枚举数值）。
 */
typedef NS_ENUM(NSInteger, FlameNativeAdInteractionType) {
    FlameNativeAdInteractionTypeUnknown = 0,      // 未知
    FlameNativeAdInteractionTypeNone = 1,         // 纯展示，无跳转
    FlameNativeAdInteractionTypeOpenURL = 2,      // 浏览器打开网页
    FlameNativeAdInteractionTypeInAppPage = 3,    // 应用内网页
    FlameNativeAdInteractionTypeDownload = 4,     // 下载应用
    FlameNativeAdInteractionTypeDial = 5,         // 拨打电话
    FlameNativeAdInteractionTypeSMS = 6,          // 发送短信
    FlameNativeAdInteractionTypeEmail = 7,        // 发送邮件
    FlameNativeAdInteractionTypeVideoDetail = 8,  // 视频详情页
    FlameNativeAdInteractionTypeWechat = 9,       // 唤起微信
    FlameNativeAdInteractionTypeOther = 100,      // 其他（第三方自定义）
} NS_SWIFT_NAME(FlameNativeAdInteractionType);

/**
 * 原生（宿主自渲染）广告素材快照（不可变）。
 *
 * 交付语义：
 * - 仅当素材通过 FlameSelfRenderNativeAd.prepareMaterial 成功准备后交付。
 * - 严格自渲染策略下，模板物料不会生成快照（见 41 报告 §模板物料处理规则），
 *   因此当前版本 renderType 恒为 FlameNativeRenderTypeSelfRender。
 * - 所有字段可为空/为零：Taku 平台不保证返回全部素材（官方《自渲染广告注意事项》）。
 * - 图片采用"UIImage / URL 双通道"：两者任一存在即视为该素材可用，
 *   不得因 URL 为空判定无素材；两者同时存在时宿主可任选（UIImage 优先）。
 */
NS_SWIFT_NAME(FlameNativeAdMaterial)
@interface FlameNativeAdMaterial : NSObject

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

/// 实际物料渲染类型（1.x 宿主自渲染路径恒为 FlameNativeRenderTypeSelfRender）
@property (nonatomic, assign, readonly) FlameNativeRenderType renderType;

/// 广告标题
@property (nonatomic, copy, readonly, nullable) NSString *title;
/// 广告描述
@property (nonatomic, copy, readonly, nullable) NSString *desc;
/// CTA 文案
@property (nonatomic, copy, readonly, nullable) NSString *ctaText;
/// 广告主名称
@property (nonatomic, copy, readonly, nullable) NSString *advertiser;

/// 广告图标图片（与 iconUrl 双通道）
@property (nonatomic, strong, readonly, nullable) UIImage *iconImage;
/// 广告图标 URL（与 iconImage 双通道）
@property (nonatomic, copy, readonly, nullable) NSString *iconUrl;

/// 广告主图图片（与 mainImageUrl 双通道）
@property (nonatomic, strong, readonly, nullable) UIImage *mainImage;
/// 广告主图 URL（与 mainImage 双通道）
@property (nonatomic, copy, readonly, nullable) NSString *mainImageUrl;

/// 组图 URL 列表（无组图时为空数组；与插槽 multiImageViews 按下标对齐）
@property (nonatomic, copy, readonly) NSArray<NSString *> *imageUrlList;

/// 主图尺寸（平台未返回时为 CGSizeZero）
@property (nonatomic, assign, readonly) CGSize mainImageSize;

/// 评分（平台未返回时为 nil）
@property (nonatomic, strong, readonly, nullable) NSNumber *rating;
/// 应用来源 / 市场
@property (nonatomic, copy, readonly, nullable) NSString *source;

/// 是否含视频标识（精确能力以 S2 渲染期 getMediaView 结果为准）
@property (nonatomic, assign, readonly) BOOL hasVideo;
/// 视频宽高比（宽/高；未知为 0）
@property (nonatomic, assign, readonly) CGFloat videoAspectRatio;
/// 视频时长（秒；未知为 0）
@property (nonatomic, assign, readonly) NSTimeInterval videoDuration;

/// 广告支持的跳转类型
@property (nonatomic, assign, readonly) FlameNativeAdInteractionType interactionType;

/// 平台 Logo URL（可能为空：平台可能不返回 logo 素材，logo 展示由 SDK 兜底）
@property (nonatomic, copy, readonly, nullable) NSString *logoUrl;

/// 广告平台 firm id（诊断用）
@property (nonatomic, assign, readonly) NSInteger networkFirmId;
/// 广告平台名称（诊断用；平台未返回时为 nil）
@property (nonatomic, copy, readonly, nullable) NSString *networkName;

@end

NS_ASSUME_NONNULL_END
