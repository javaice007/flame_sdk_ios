// IOS-NATIVE-S3 客户接入示例（Objective-C，可编译）
// 编译验证：clang -fsyntax-only -isystem <flame_sdk_ios.framework 所在目录> SelfRenderNativeObjCExample.m
#import <UIKit/UIKit.h>
#import <flame_sdk_ios/flame_sdk_ios.h>

@interface SelfRenderNativeObjCExample : NSObject
- (void)loadAdInViewController:(UIViewController *)viewController;
@end

@implementation SelfRenderNativeObjCExample {
    UIViewController *_hostViewController;
    id<FlameNativeAd> _nativeAd;          // 生命周期内强持有；destroy 后置 nil
    UIView *_adContainer;                 // 宿主自建广告容器
    UIButton *_closeButton;               // 统一关闭组件（slots.dislikeButton）
    UILabel *_titleLabel;
    UILabel *_descLabel;
    UILabel *_ctaLabel;
    UIImageView *_iconImageView;
    UIView *_mediaSlotView;               // SDK MediaView 将挂载于此
    UILabel *_adMarkLabel;                // 广告字样
}

- (void)loadAdInViewController:(UIViewController *)viewController {
    _hostViewController = viewController;

    // 1. 宿主自建卡片 UI（icon/标题/描述/媒体槽/CTA/关闭钮/广告字样）
    [self buildHostCardUI];

    // 2. 创建实例（placementId 为 Flame 广告位 ID）
    SelfRenderNativeListener *listener = [[SelfRenderNativeListener alloc] init];
    __weak typeof(self) weakSelf = self;
    listener.onAdLoaded = ^{
        // 3. 加载成功 → 准备素材（原子消费一条 Offer）
        [weakSelf.nativeAd prepareMaterial];
    };
    listener.onAdMaterialReady = ^(FlameNativeAdMaterial *material) {
        // 4. 素材就绪 → 填充宿主文案 + 提交绑定（渲染）
        [weakSelf fillUIWithMaterial:material];
        [weakSelf bindMaterial];
    };
    listener.onAdRenderSuccess = ^{
        // 渲染提交成功（≠曝光；曝光以 onAdShow 为准）
    };
    listener.onAdShow = ^{
        // SDK 正式曝光
    };
    listener.onAdRevenue = ^(FlameAdRevenueInfo *revenue) {
        // 收益：revenue 为 NSDecimalNumber（publisher_revenue 原值，缺失时为 nil）
        NSLog(@"revenue=%@ %@ precision=%@ id=%@",
              revenue.revenue.stringValue, revenue.currency,
              revenue.precision, revenue.impressionId);
    };
    listener.onAdClosed = ^{
        // 5. 统一关闭：宿主只需移除卡片（SDK 已完成交互/释放/去重）
        [weakSelf removeAdCard];
        weakSelf.nativeAd = nil;
    };
    listener.onAdError = ^(NSString *code, NSString *desc) {
        NSLog(@"native error %@ %@", code, desc);
    };

    _nativeAd = [FlameSdk createSelfRenderNativeAdWithViewController:viewController
                                                         placementId:@"<flame-native-placement-id>"
                                                            listener:listener];
    [_nativeAd loadWithUserId:@"" userCustomData:@"" width:_adContainer.bounds.size.width height:0];
}

- (void)buildHostCardUI {
    _adContainer = [[UIView alloc] init];
    _closeButton = [[UIButton alloc] initWithFrame:CGRectMake(0, 0, 24, 24)];
    [_closeButton setTitle:@"✕" forState:UIControlStateNormal];
    _titleLabel = [[UILabel alloc] init];
    _titleLabel.numberOfLines = 2;
    _descLabel = [[UILabel alloc] init];
    _descLabel.numberOfLines = 2;
    _ctaLabel = [[UILabel alloc] init];
    _iconImageView = [[UIImageView alloc] init];
    _mediaSlotView = [[UIView alloc] init];
    _adMarkLabel = [[UILabel alloc] init];
    _adMarkLabel.text = @"广告";
}

- (void)fillUIWithMaterial:(FlameNativeAdMaterial *)material {
    _titleLabel.text = material.title;
    _descLabel.text = material.desc;
    _ctaLabel.text = material.ctaText ?: @"查看详情";
    _iconImageView.image = material.iconImage;
}

- (void)bindMaterial {
    FlameNativeAdRenderSlots *slots = [[FlameNativeAdRenderSlots alloc] init];
    slots.containerView = _adContainer;
    slots.adRootView = _adContainer;                       // 广告根视图
    slots.mediaSlotView = _mediaSlotView;                  // SDK MediaView 挂载槽
    slots.titleLabel = _titleLabel;
    slots.descLabel = _descLabel;
    slots.ctaLabel = _ctaLabel;
    slots.iconImageView = _iconImageView;
    slots.dislikeButton = _closeButton;                    // 统一关闭组件（合规必填）
    slots.adMarkSlotView = _adMarkLabel;                   // 广告字样（宿主自绘）
    slots.clickableViews = @[_titleLabel, _descLabel, _ctaLabel];  // 仅注册业务点击区
    [_nativeAd bindMaterialWithSlots:slots];
}

- (void)removeAdCard {
    [_adContainer removeFromSuperview];
}

// 主动解绑（宿主业务语义；不产生 onAdClosed）
- (void)unbindAd {
    [_nativeAd unbindMaterial];
}

// 销毁（页面退出/卡片永久移除）
- (void)destroyAd {
    [_nativeAd destroy];
    _nativeAd = nil;
}

@end
