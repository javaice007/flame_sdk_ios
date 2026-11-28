# 官方 Demo 仓库调研证据：TakuMediation/Taku_iOS_Demo（Native 自渲染）

> 访问日期：2026-11-28　|　方式：只读抓取 `raw.githubusercontent.com`（全部 HTTP 200）　|　采集：后台子代理，逐字抄录
> 性质：**第三方官方仓库的摘录**，用于交叉验证 SDK 行为；实现依据仍以本仓 Pods 内 6.5.84 头文件为准（见 `sdk-6.5.84-native-headers.txt`）。

## 1. 仓库基本事实

| 项 | 值 |
|---|---|
| 默认分支 | `main`（`master` 为 301 跳转别名） |
| 最近提交 | `395fbb0fae5cbc62ee727ee2c609664c3ee61b00`，2026-09-15，"Updated to v6.5.82" |
| Demo 所用 SDK | `pod 'AnyThinkiOS','6.5.82'`（`OCDemo_6.5.xx/Podfile`、`SwiftDemo/Podfile`）。**低于本项目的 6.5.84** |
| Podfile.lock | 不存在（`.gitignore` 含 `*/Podfile.lock`） |
| 官方文档所列 Demo 类名的现状 | `ATNativeSelfRenderViewController` / `ATNativeListViewController` / `ATDrawListViewController` / `ATNativeExpressViewController` / `ATNativeSelfRenderView` **只存在于历史提交 `335b5044e03414f103106bdedd01249f9da11cad`（2024-09-06，SDK 6.3.75）**；`main` 已整体重构为下方文件，且**全屏单元格（Draw）示例已移除** |

### 1.1 `main` 上的 Native 文件（OC Demo）

```
OCDemo_6.5.xx/Podfile
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/SingleSelfRender/SelfRenderVC.h / .m          （单个自渲染，358 行）
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/SelfRenderView/SelfRenderView.h / .m          （自定义广告视图，230 行）
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/Feed(SelfRender)/FeedSelfRenderVC.h / .m      （信息流自渲染，467 行）
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/Feed(Template)/FeedTemplateVC.h / .m          （信息流模板）
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/SingleExpress/ExpressVC.h / .m                （单个模板）
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/AdDisplayVC/AdDisplayVC.h / .m
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/Resource/Cell/AdCell.h / .m                   （信息流广告 cell）
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/Resource/Cell/CustomCell.h / .m / .xib
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/Resource/OfferAdModel/DemoOfferAdModel.h / .m
OCDemo_6.5.xx/iOSDemo/AdDemo/Native/Resource/MenuVC/NativeTypeSelectVC.h / .m
OCDemo_6.5.xx/iOSDemo/Others/Tools/Tools.h / .m                                   （getOfferInfo:）
OCDemo_6.5.xx/iOSDemo/AdDemo/Tools&Manager/AdLoadConfig/AdLoadConfigTool.h / .m
OCDemo_6.5.xx/iOSDemo/CustomAdapter_6.5.xx/Native/DemoCustomNative{Adapter,Delegate,Object}.{h,m}  （自定义 Adapter 示例）
```

Swift Demo 对应：`SwiftDemo/SwiftDemo/AdDemo/Native/NativeSelfRenderVC.swift`、`NativeResources/SelfRender/{SelfRenderView,AdCell,FeedCustomCell}.swift`、`FeedSelfRenderVC.swift`、`NativeExpressVC.swift`、`FeedTemplateVC.swift`。

`main` 上**没有**：NativeMix/混出示例、摇一摇、Native Banner/自渲染 Banner、独立 "Native Offer" 示例、贴片示例。

URL 根：`https://raw.githubusercontent.com/TakuMediation/Taku_iOS_Demo/main/OCDemo_6.5.xx/iOSDemo/AdDemo/Native/`
历史版 URL 根：`https://raw.githubusercontent.com/TakuMediation/Taku_iOS_Demo/335b5044e03414f103106bdedd01249f9da11cad/TakuSDKDemo/TakuSDKDemo/Native/`

## 2. 新旧两代 Demo 的行为差异（必须注明引用哪一代）

| 行为 | 历史版 `335b5044`（SDK 6.3.75） | 当前 `main`（SDK 6.5.82） |
|---|---|---|
| `destroyNative` | 全仓无 | 关闭按钮回调与 `dealloc` 中调用 |
| `didRevenueForPlacementID:extra:` | 无 | 有（打印 extra） |
| 加载失败重试 | 无 | 3 次指数退避（`pow(2, MIN(3, retryAttempt))` 秒） |
| 点击注册是否含 mediaView | **含** | **不含** |
| `didEndPlayingVideoInAdView` / `didCloseDetailInAdView` | 仅日志，不移除广告 | 仅日志，不移除广告 |
| 自渲染视图持有 logoImageView | 有并绑定 `prepareInfo.logoImageView` | **无该属性**；logo 改由 `config.logoViewFrame` / `preferredAdLogoPosition` 控制 |
| 关闭按钮回调 | 单页：`removeFromSuperview` + 置 nil；信息流：仅日志 | 单页：`removeAd` + 预加载下一条；信息流：从数据源移除并 `destroyNative` |

> 另注：官方文档 JDKIwh 的"完整展示代码"把 `mediaView` 加入了 `clickableViewArray`，与最新 Demo（不含）不一致——属**需真机验证**的差异点。

## 3. 当前 `main` 关键代码（逐字摘录）

### 3.1 `SingleSelfRender/SelfRenderVC.m` — 加载

```objc
- (void)loadAd {
    NSMutableDictionary * loadConfigDict = [NSMutableDictionary dictionary];
    //设置请求广告的尺寸
    [loadConfigDict setValue:[NSValue valueWithCGSize:CGSizeMake(SelfRenderViewWidth, SelfRenderViewHeight)] forKey:kATExtraInfoNativeAdSizeKey];
    //开启根据宽度，请求自适应高度的广告，仅部分广告平台有效（穿山甲、JD、快手）
    [loadConfigDict setValue:@YES forKey:kATNativeAdSizeToFitKey];
    // 给视频播放器设置frame
    [loadConfigDict setValue:[NSValue valueWithCGRect:CGRectMake(0, 0, SelfRenderViewMediaViewWidth, SelfRenderViewMediaViewHeight)] forKey:kATExtraInfoMediaViewFrameKey];
    [[ATAdManager sharedManager] loadADWithPlacementID:Native_SelfRender_PlacementID extra:loadConfigDict delegate:self];
}
```

### 3.2 `SelfRenderVC.m` — 展示（顺序即官方要求）

```objc
- (void)showAd {
    //场景统计功能，可选接入
    [[ATAdManager sharedManager] entryNativeScenarioWithPlacementID:Native_SelfRender_PlacementID scene:Native_SelfRender_SceneID];
    //检查是否有就绪
    if (![[ATAdManager sharedManager] nativeAdReadyForPlacementID:Native_SelfRender_PlacementID]) {
        [self loadAd];
        return;
    }
    ATNativeADConfiguration *config = [[ATNativeADConfiguration alloc] init];
    config.ADFrame = CGRectMake(0, 0, SelfRenderViewWidth, SelfRenderViewHeight);
    // 对于部分广告平台，给媒体视图进行占位布局，在后面添加到自定义视图后，请再次进行一次布局
    config.mediaViewFrame = CGRectMake(0, 0, SelfRenderViewMediaViewWidth, SelfRenderViewMediaViewHeight);
    config.delegate = self;
    config.rootViewController = self;
    config.sizeToFit = YES;
    //设置仅wifi模式才自动播放，部分广告平台有效
    config.videoPlayType = ATNativeADConfigVideoPlayOnlyWiFiAutoPlayType;
    // 设置logo frame
    config.logoViewFrame = CGRectMake(kScreenW-50-10, SelfRenderViewHeight-50-10, 50, 50);
    //设置广告平台logo位置偏好(部分广告平台无法进行精确设置，则通过下面代码设置，Demo示例中均演示为右下角的情况)
    //若素材offer中logoUrl或logo有值时，才可以通过SelfRenderView中布局进行设置，没有值请使用本方法中的示例进行精确控制或者偏好位置设置。
    [ATAPI sharedInstance].preferredAdLogoPosition = ATAdLogoPositionBottomRightCorner;

    // 获取offer广告对象,获取后消耗一条广告缓存
    ATNativeAdOffer *offer = [[ATAdManager sharedManager] getNativeAdOfferWithPlacementID:Native_SelfRender_PlacementID scene:Native_SelfRender_SceneID];
    self.nativeAdOffer = offer;
    // 创建自渲染视图view，同时根据offer信息内容去赋值
    SelfRenderView *selfRenderView = [[SelfRenderView alloc] initWithOffer:offer];
    ATNativeADView *nativeADView = [[ATNativeADView alloc] initWithConfiguration:config currentOffer:offer placementID:Native_SelfRender_PlacementID];

    // 获取mediaView，需要自行添加到自渲染视图上，必须调用
    UIView *mediaView = [nativeADView getMediaView];
    if (mediaView) {
        selfRenderView.mediaView = mediaView;
    }
    // 设置需要注册点击事件的UI控件，最好不要把信息流的父视图整体添加到点击事件中，不然可能会出现点击关闭按钮，还触发了点击信息流事件。
    // 关闭按钮(dislikeButton)无需注册点击事件
    NSMutableArray *clickableViewArray = [NSMutableArray array];
    [clickableViewArray addObjectsFromArray:@[selfRenderView.iconImageView,
                                              selfRenderView.titleLabel,
                                              selfRenderView.textLabel,
                                              selfRenderView.ctaLabel,
                                              selfRenderView.mainImageView]];
    [nativeADView registerClickableViewArray:clickableViewArray];

    //绑定组件
    ATNativePrepareInfo *info = [ATNativePrepareInfo loadPrepareInfo:^(ATNativePrepareInfo * prepareInfo) {
        prepareInfo.textLabel = selfRenderView.textLabel;
        prepareInfo.advertiserLabel = selfRenderView.advertiserLabel;
        prepareInfo.titleLabel = selfRenderView.titleLabel;
        prepareInfo.ratingLabel = selfRenderView.ratingLabel;
        prepareInfo.iconImageView = selfRenderView.iconImageView;
        prepareInfo.mainImageView = selfRenderView.mainImageView;
        prepareInfo.ctaLabel = selfRenderView.ctaLabel;
        prepareInfo.dislikeButton = selfRenderView.dislikeButton;
        prepareInfo.mediaView = selfRenderView.mediaView;
    }];
    [nativeADView prepareWithNativePrepareInfo:info];
    //渲染广告
    [offer rendererWithConfiguration:config selfRenderView:selfRenderView nativeADView:nativeADView];
    self.adView = nativeADView;
    AdDisplayVC *showVc = [[AdDisplayVC alloc] initWithAdView:nativeADView offer:offer adViewSize:CGSizeMake(SelfRenderViewWidth, SelfRenderViewHeight)];
    [self.navigationController pushViewController:showVc animated:YES];
}
```

### 3.3 `SelfRenderVC.m` — 销毁与回调

```objc
- (void)removeAd {
    if (self.adView && self.adView.superview) {
        [self.adView removeFromSuperview];
    }
    [self.adView destroyNative];
    self.adView = nil;
    // 更及时销毁offer
    [self.selfRenderView destory];
    self.selfRenderView = nil;
}
- (void)dealloc {
    //目的是正确释放:[self.adView destroyNative];
    [self removeAd];
}
- (void)didTapCloseButtonInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    // 销毁广告
    [self removeAd];
    // 预加载下一个广告
    [self loadAd];
}
- (void)didRevenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra {
    ATDemoLog(@"didRevenueForPlacementID:%@ with extra: %@", placementID,extra);
}
// didEndPlayingVideoInAdView / didCloseDetailInAdView：仅 ATDemoLog + showLog，不移除广告
// didFailToLoadADWithPlacementID:error:：retryAttempt >= 3 则返回；否则延迟 pow(2, MIN(3, retryAttempt)) 秒重试
```

### 3.4 `SelfRenderView.m` — 素材赋值与 offer 持有

```objc
@interface SelfRenderView()
@property(nonatomic, strong) ATNativeAdOffer *nativeAdOffer;   // 视图自己强持有 offer
@end
- (void)destory {
    //及时销毁 offer
    _nativeAdOffer = nil;                                       // "销毁 offer" = 释放强引用，无 SDK 接口
}
- (void)setupUI {
    if (self.nativeAdOffer.nativeAd.icon) {
        self.iconImageView.image = self.nativeAdOffer.nativeAd.icon;
    } else {
        [self.iconImageView sd_setImageWithURL:[NSURL URLWithString:self.nativeAdOffer.nativeAd.iconUrl]];
    }
    if (self.nativeAdOffer.nativeAd.mainImage) {
        self.mainImageView.image = self.nativeAdOffer.nativeAd.mainImage;
    } else {
        [self.mainImageView sd_setImageWithURL:[NSURL URLWithString:self.nativeAdOffer.nativeAd.imageUrl]];
    }
    self.advertiserLabel.text = self.nativeAdOffer.nativeAd.advertiser;
    self.titleLabel.text = self.nativeAdOffer.nativeAd.title;
    self.textLabel.text = self.nativeAdOffer.nativeAd.mainText;
    self.ctaLabel.text = [NSString stringWithFormat:@"%@", self.nativeAdOffer.nativeAd.ctaText.length!=0 ? self.nativeAdOffer.nativeAd.ctaText : @"查看详情"];
    self.ratingLabel.text = ...;
    // yandex平台支持，有返回时必须渲染
    self.domainLabel.text = self.nativeAdOffer.nativeAd.domain;
    self.warningLabel.text = self.nativeAdOffer.nativeAd.warning;
}
- (void)setMediaView:(UIView *)mediaView {
    _mediaView = mediaView;
    if (mediaView) {
        [self addSubview:mediaView];
        [mediaView mas_updateConstraints:^(MASConstraintMaker *make) {
            make.edges.equalTo(self.mainImageView);
        }];
    }
}
```

### 3.5 `Feed(SelfRender)/FeedSelfRenderVC.m` — 信息流与 cell

```objc
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    DemoOfferAdModel *offerModel = self.dataSourceArray[indexPath.row];
    if (offerModel.isNativeAd) {
        // 存在新的广告，可以刷新
        ATNativeAdOffer *offer = [self getOfferAndLoadNext];
        if (offer) {
            offerModel.nativeADView = [self getNativeADViewWithOffer:offer];
            offerModel.offer = offer;
        }
        AdCell *cell = [[AdCell alloc] initWithStyle:0 reuseIdentifier:@"AdCell"];   // 广告 cell 每次新建，不复用
        cell.adView = offerModel.nativeADView;
        return cell;
    }else{
        CustomCell *cell = [tableView dequeueReusableCellWithIdentifier:@"CustomCell"];
        return cell;
    }
}
- (ATNativeAdOffer *)getOfferAndLoadNext {
    //场景统计功能，可选接入
    [[ATAdManager sharedManager] entryNativeScenarioWithPlacementID:Feed_Native_SelfRender_PlacementID scene:Feed_Native_SelfRender_SceneID];
    ATNativeAdOffer *offer = [[ATAdManager sharedManager] getNativeAdOfferWithPlacementID:Feed_Native_SelfRender_PlacementID];
    // load next
    [self loadNativeAd];
    return offer;
}
// getNativeADViewWithOffer: 内，renderer 之后：
    [nativeADView.logoImageView mas_remakeConstraints:^(MASConstraintMaker *make) {
        make.right.bottom.equalTo(nativeADView).offset(-25);
        make.width.height.equalTo(@15);
    }];
    //隐藏logo，谨慎使用，请阅读文档：自渲染广告注意事项
    //nativeADView.logoImageView.hidden = YES;
// 绑定注释：哪些组件需要绑定，哪些不需要，请参考文档：原生广告注意事项
- (void)removeAd:(ATNativeADView *)nativeADView {
    for (...) {
        if (offerModel.isNativeAd && offerModel.nativeADView == nativeADView) {   // 用 adView 身份定位
            if (nativeADView && nativeADView.superview) {
                [nativeADView removeFromSuperview];
            }
            //销毁广告视图
            [nativeADView destroyNative];
            //销毁offer
            offerModel.offer = nil;
            offerModel.nativeADView = nil;
            [self.dataSourceArray removeObject:offerModel];
            [self.feedTableView reloadData];
            break;
        }
    }
}
```

`DemoOfferAdModel`：`@property(nonatomic, strong) ATNativeADView *nativeADView; @property(nonatomic, strong) ATNativeAdOffer *offer; @property(nonatomic, assign) BOOL isNativeAd;`
`AdCell.setAdView:`：先 `[_adView removeFromSuperview]`，再把新 adView 加进 `bgView` 并约束到 `adView.frame.size`。
信息流页**没有** `willDisplayCell` / `didEndDisplayingCell` 处理，`AdCell` **没有** `prepareForReuse`。
`dealloc` 仅注释"销毁没有释放的广告"。

### 3.6 `AdLoadConfigTool.m` — sizeToFit 说明

```objc
+ (void)native_loadExtraConfigAppend_SizeToFit:(NSMutableDictionary *)config {
    //开启根据宽度，请求自适应高度的广告，仅部分广告平台有效（穿山甲、JD、快手）
    [config setValue:@YES forKey:kATNativeAdSizeToFitKey];
}
```

## 4. 历史版 `335b5044` 中的补充事实

- `ATNativeSelfRenderViewController.m` 的 `checkAd`：`getNativeValidAdsForPlacementID:` 与 `checkNativeLoadStatusForPlacementID:` **仅用于打印缓存信息**。
- `ATNativeListViewController.m` 的 `loadNativeAd` extra：`kATExtraNativeImageSizeKey: kATExtraNativeImageSize690_388`、`kATNativeAdSizeToFitKey:@YES`、`kATExtraNativeIconImageSizeKey: @(AT_SIZE_72X72)`、`kATExtraStartAPPNativeMainImageSizeKey:@(AT_SIZE_1200X628)`。
- `ATNativeListViewController` 的 `didTapCloseButtonInAdView` 仅日志；无 `dealloc` / `willDisplayCell` / `didEndDisplayingCell`。
- 旧 `ATNativeSelfRenderView` 有 `logoImageView`，素材 logo 逻辑：`logoUrl` → `logo` → 都没有时按 `networkFirmID == 15`（CSJ）使用内置图。
- 旧 `ATNativeSelfRenderViewController.didShowNativeAdInAdView:`：`adView.mainImageView.hidden = [adView isVideoContents];`（视频广告隐藏主图）。

## 5. 对设计直接相关的结论（由 Demo 佐证）

| 问题 | Demo 佐证 |
|---|---|
| offer 是否一次性 | 是。每个 offer 新建 `SelfRenderView` + `ATNativeADView`，全仓无重复渲染同一 offer 的代码 |
| `destroyNative` 时机 | 关闭按钮回调 + `dealloc`；顺序 `removeFromSuperview → destroyNative → nil` |
| offer 如何"销毁" | 释放强引用（`_nativeAdOffer = nil`），无 SDK 销毁接口 |
| 视频播完 / 落地页关闭 | 两代 Demo 都只打日志，不移除广告 |
| 点击注册集合 | 新版：icon / title / text / cta / mainImage（不含 mediaView、不含关闭按钮、不含父视图）；旧版额外含 mediaView；官方文档完整示例含 mediaView → 差异需真机验证 |
| mediaView 来源 | `[nativeADView getMediaView]`，宿主自行 `addSubview` |
| logo | 新版由 SDK 在 `nativeADView` 内添加 `logoImageView`，位置用 `config.logoViewFrame` / `preferredAdLogoPosition` / 渲染后约束控制 |
| 模板与自渲染区分 | 历史版用 `[nativeADView getCurrentNativeAdRenderType] == ATNativeAdRenderExpress` 在渲染后判断；当前版靠后台分广告位 |
| 信息流做法 | 广告 cell 不复用；数据模型强持有 offer + adView；取 offer 后立即发起下一次 load；关闭时按 `adView` 身份定位并销毁 |
