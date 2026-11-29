//
//  FlameNativeAdRenderSlots.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S1: host-side slot contract for binding a prepared native
//  self-render material. Contract is frozen in S1; the UI binder that
//  consumes it lands in S2 (mounting, prepareInfo translation, click
//  registration, renderer invocation).
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/**
 * 宿主自渲染插槽契约（宿主构造，传给 S2 的绑定接口）。
 *
 * 目标视图层级（契约）：
 *   宿主展示容器 containerView
 *   └── SDK 广告包装视图（embededAdView，由 SDK 在绑定期挂载）
 *       └── 宿主广告根视图 adRootView（宿主创建与布局）
 *           ├── 素材组件（标题/描述/CTA/图标/主图/组图/评分/广告主）
 *           ├── 媒体插槽 mediaSlotView（SDK 管理的 MediaView 挂载处）
 *           ├── 广告标识 adMarkSlotView（宿主自绘"广告"字样时提供）
 *           └── 关闭按钮 dislikeButton（合规必填，SDK 接管点击）
 *
 * 契约要点：
 * - SDK 只拥有并挂载自己的广告包装视图，不清空容器既有子视图；
 * - 宿主根视图既是素材组件的容器，也是素材填充与点击注册的边界；
 * - mediaSlotView 不限于视频广告：部分平台图片广告同样返回 SDK 管理的
 *   MediaView，是否需要挂载以绑定期 getMediaView 实际结果为准；
 * - 平台 Logo 由 SDK 自行添加（6.2.95+），logoFrame 仅调整位置，不可隐藏。
 */
NS_SWIFT_NAME(FlameNativeAdRenderSlots)
/** S3：值对象语义——slots 可能被 SDK/宿主跨边界持有（快照/诊断/fake 采集），
 *  统一提供 copy 语义（浅拷贝：字段皆为 UI 引用与值类型）。
 */
@interface FlameNativeAdRenderSlots : NSObject <NSCopying>

/// 【必填】宿主展示容器：SDK 广告包装视图的挂载点（SDK 不清空其既有子视图）
@property (nonatomic, weak, nullable) UIView *containerView;

/// 【必填】宿主广告根视图（宿主创建、宿主布局）
@property (nonatomic, weak) UIView *adRootView;

/// 【条件必填】媒体插槽：当绑定期 SDK 返回真实 MediaView 时必须提供；
/// 图片广告同样适用（优量汇等平台图片广告也会返回 MediaView）
@property (nonatomic, weak, nullable) UIView *mediaSlotView;

// —— 宿主素材组件：传入则由 SDK 填充素材并参与渲染；不展示的元素不传 ——

/// 广告标题（UILabel；Taku 仅支持 UILabel 绑定）
@property (nonatomic, weak, nullable) UILabel *titleLabel;
/// 广告描述（UILabel）
@property (nonatomic, weak, nullable) UILabel *descLabel;
/// CTA 文案标签（UILabel；宿主若用按钮，可自行展示 ctaText 并把按钮加入 clickableViews）
@property (nonatomic, weak, nullable) UILabel *ctaLabel;
/// 广告主名称（UILabel）
@property (nonatomic, weak, nullable) UILabel * advertiserLabel;
/// 评分（UILabel）
@property (nonatomic, weak, nullable) UILabel *ratingLabel;
/// 图标（UIImageView）
@property (nonatomic, weak, nullable) UIImageView *iconImageView;
/// 主图（UIImageView）
@property (nonatomic, weak, nullable) UIImageView *mainImageView;
/// 组图视图（有序数组，与素材 imageUrlList 按下标对齐；nil 条目表示该位不渲染）
@property (nonatomic, copy, nullable) NSArray<UIImageView *> *multiImageViews;

/// 【绑定必填】关闭按钮：合规"一键关闭"要求；SDK 接管点击并回调 onAdClosed，
/// 不得加入 clickableViews
@property (nonatomic, weak, nullable) UIButton *dislikeButton;

/// 【可选】"广告"字样插槽：宿主自绘广告字样时提供；
/// 缺省时由 SDK 在绑定期添加默认广告标识（位置左上角），该标识不得隐藏
@property (nonatomic, weak, nullable) UIView *adMarkSlotView;

/// 【可选】平台 Logo 位置（adRootView 坐标系）；CGRectZero = SDK 默认（右下角 50×50）
@property (nonatomic, assign) CGRect logoFrame;

/// 【必填≥1】业务点击区域：仅叶子业务视图；不得包含 containerView / adRootView /
/// mediaSlotView / dislikeButton / 素材组件以外的父视图；空或含非法视图时绑定被拒绝
@property (nonatomic, copy, nullable) NSArray<UIView *> *clickableViews;

@end

NS_ASSUME_NONNULL_END
