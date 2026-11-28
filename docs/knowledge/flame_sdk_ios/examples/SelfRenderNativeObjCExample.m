// IOS-NATIVE-S3 客户接入示例（Objective-C，可编译）
// 编译验证（S5-P21，对最终候选 XCFramework 实测）：
// xcrun clang -fobjc-arc -arch arm64 -isysroot <iphoneos SDK> -F <xcframework 目录> -mios-version-min=13.0 -c SelfRenderNativeObjCExample.m
#import <UIKit/UIKit.h>
#import <flame_sdk_ios/flame_sdk_ios.h>

// —— 自足回调包装（客户侧内联定义即可，不依赖 SDK/Demo 辅助类）——
// FlameNativeListener 全部回调为 @optional；宿主只需实现关心的回调。
@interface SelfRenderNativeListener : NSObject <FlameNativeListener>
@property (nonatomic, copy) void (^onAdLoaded)(void);
@property (nonatomic, copy) void (^onAdError)(NSString *code, NSString *desc);
@property (nonatomic, copy) void (^onAdShow)(void);
@property (nonatomic, copy) void (^onAdClicked)(void);
@property (nonatomic, copy) void (^onAdClosed)(void);
@property (nonatomic, copy) void (^onAdMaterialReady)(FlameNativeAdMaterial *material);
@property (nonatomic, copy) void (^onAdRenderSuccess)(void);
@property (nonatomic, copy) void (^onAdRenderFailed)(NSString *code, NSString *desc);
@property (nonatomic, copy) void (^onAdRevenue)(FlameAdRevenueInfo *revenue);
@property (nonatomic, copy) void (^onAdVideoStart)(void);
@property (nonatomic, copy) void (^onAdVideoEnd)(void);
@property (nonatomic, copy) void (^onAdDetailClosed)(void);
@end

@implementation SelfRenderNativeListener
- (void)onAdLoaded { if (self.onAdLoaded) self.onAdLoaded(); }
- (void)onAdError:(NSString *)code desc:(NSString *)desc { if (self.onAdError) self.onAdError(code, desc); }
- (void)onAdShow { if (self.onAdShow) self.onAdShow(); }
- (void)onAdClicked { if (self.onAdClicked) self.onAdClicked(); }
- (void)onAdClosed { if (self.onAdClosed) self.onAdClosed(); }
- (void)onAdMaterialReady:(FlameNativeAdMaterial *)m { if (self.onAdMaterialReady) self.onAdMaterialReady(m); }
- (void)onAdRenderSuccess { if (self.onAdRenderSuccess) self.onAdRenderSuccess(); }
- (void)onAdRenderFailed:(NSString *)c desc:(NSString *)d { if (self.onAdRenderFailed) self.onAdRenderFailed(c, d); }
- (void)onAdRevenue:(FlameAdRevenueInfo *)r { if (self.onAdRevenue) self.onAdRevenue(r); }
- (void)onAdVideoStart { if (self.onAdVideoStart) self.onAdVideoStart(); }
- (void)onAdVideoEnd { if (self.onAdVideoEnd) self.onAdVideoEnd(); }
- (void)onAdDetailClosed { if (self.onAdDetailClosed) self.onAdDetailClosed(); }
@end

@interface SelfRenderNativeObjCExample : NSObject
- (void)loadAdInViewController:(UIViewController *)viewController;
@end

@interface SelfRenderNativeObjCExample () 
@property (nonatomic, strong) id<FlameSelfRenderNativeAd> nativeAd;  // 生命周期内强持有；destroy 后置 nil
@end

@implementation SelfRenderNativeObjCExample {
    UIViewController *_hostViewController;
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

    self.nativeAd = [FlameSdk createSelfRenderNativeAdWithViewController:viewController
                                                         placementId:@"<flame-native-placement-id>"
                                                            listener:listener];
    [self.nativeAd loadWithUserId:@"" userCustomData:@"" width:_adContainer.bounds.size.width height:0];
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
    [self.nativeAd bindMaterialWithSlots:slots];
}

- (void)removeAdCard {
    [_adContainer removeFromSuperview];
}

// 主动解绑（宿主业务语义；不产生 onAdClosed）
- (void)unbindAd {
    [self.nativeAd unbindMaterial];
}

// 销毁（页面退出/卡片永久移除）
- (void)destroyAd {
    [self.nativeAd destroy];
    self.nativeAd = nil;
}

@end
