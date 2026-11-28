# 官方帮助中心（help.takuad.com）访问记录与逐字摘录

> 访问日期：2026-11-28　|　方式：全文抓取（页面为服务端渲染，正文可直接读取）
> 标注 `[直接]` = 本会话主代理亲自抓取；`[子代理]` = 后台调研子代理抓取后转述。
> 实现依据优先级：**Pods 内 6.5.84 头文件 > 本文件官方资料 > 官方 Demo**。

## A. [直接] 原生广告（主文档）

- URL：https://help.takuad.com/docs/JDKIwh
- 标题：原生广告-Taku | 帮助中心　|　页面标注最近修改：2026-04-01　|　状态：**已读全文**

### A.1 集成建议（原文）

| 类型 | 说明 | 注意事项 | Demo示例代码所在位置 |
|---|---|---|---|
| 自渲染 | 由第三方广告平台返回广告素材由开发者来拼接。第三方后台的类型选择需要和Taku后台一致，否则会导致错误。 | 自渲染原生广告注意事项 | 单个自渲染: ATNativeSelfRenderViewController；全屏单元格上下滚动: ATDrawListViewController；非全屏单元格上下滚动: ATNativeListViewController |
| 模板渲染 | 第三方广告平台返回渲染好的视图，您可以直接将其添加到一个容器以展示。 | 不同广告平台的模板广告有自己的广告宽高比例……请您尽量在广告平台后台选择宽高比例一样或者接近的模板 | ATNativeExpressViewController |

> 注：表中 Demo 类名与官方仓库现状不一致，见 `official-demo-taku-ios.md` §1。

### A.2 展示广告（原文要点）

> 通过 ATNativeAdOffer 类中获取 nativeAd 对象，步骤如下：
> 1. 通过 nativeAd 的 isExpressAd 方法判断是自渲染广告还是模板广告。
> 2. 根据广告类型选择对应的集成方式。

| 渲染方式 | 实现步骤 |
|---|---|
| 自渲染 | 1. 根据获取的 nativeAd 给自渲染视图赋值，创建 ATNativeADView 对象，查看是否有 mediaView，并注册点击事件。 2. 调用 ATNativePrepareInfo 的 loadPrepareInfo 方法进行自渲染控件的绑定，绑定需展示的控件，其他不展示的不需要绑定。 3. 调用 ATNativeAdOffer 的 rendererWithConfiguration: selfRenderView: nativeADView: 方法完成渲染步骤。 |
| 模板渲染 | 1. 根据获取 offer 和 新建 ATNativeADConfiguration 对象配置去创建 ATNativeADView 对象 2. 调用 ATNativeAdOffer 的 rendererWithConfiguration: selfRenderView: nativeADView: 方法完成渲染步骤，selfRenderView 传入 nil。 |

### A.3 自渲染步骤（原文）

> 2. 创建自定义广告视图类，它用来负责原生自渲染广告展示。在自定义广告视图类中，您需要创建广告视图需要展示的UI元素，并把获取的offer素材内容赋值给UI元素。
> 由于Admob的Native需要使用GADNativeAdView来呈现，目前不支持xib和Storyboard布局。
>
> 4. 获取mediaview，用来展示第三方广告平台的视频、图片等，如果没有提供，则返回nil。
> // 注意：优量汇平台不管是视频广告还是图片广告都会返回该值
> UIView *mediaView = [nativeADView getMediaView];
>
> 注册点击事件，最好不要把信息流的父视图整体添加到点击事件中，不然可能会出现点击关闭按钮，还触发了点击信息流事件。

完整展示代码（节选，原文）：

```objc
// 注册点击事件，最好不要把信息流的父视图整体添加到点击事件中，不然可能会出现点击关闭按钮，还触发了点击信息流事件。
NSMutableArray *array = [[@[selfRenderView.iconImageView] mutableCopy];
if (mediaView) {
    [array addObject:mediaView];
    [selfRenderView addSubview:mediaView];
    ...
}
[nativeADView registerClickableViewArray:array];

// 绑定 自渲染视图 控件
// 假设不需要大图或者视频的信息流，loadPrepareInfo不需要给mediaView和mainImageView赋值。
ATNativePrepareInfo *info = [ATNativePrepareInfo loadPrepareInfo:^(ATNativePrepareInfo * _Nonnull prepareInfo) {
    prepareInfo.textLabel = selfRenderView.textLabel;
    ......
}];
[nativeADView prepareWithNativePrepareInfo:info];

// 渲染广告
[offer rendererWithConfiguration:config selfRenderView:selfRenderView nativeADView:nativeADView];
 // 展示广告
[self.view addSubview:nativeADView];
```

### A.4 模板流程（原文要点）

> 因部分平台模板广告宽高可能返回0，需要兼容兜底处理，建议设置为load传入的size宽高

### A.5 广告场景统计（原文）

> 统计场景到达率，呈现在后台的 数据报表 -> 漏斗分析报表 -> 到达广告场景 ，在展示广告前调用。
> `- (void)entryNativeScenarioWithPlacementID:(NSString *)placementID scene:(NSString *)scene;`
> 使用示例，在展示广告前调用。`[[ATAdManager sharedManager] entryNativeScenarioWithPlacementID:@"您的广告位ID" scene:@"您的场景ID，若使用默认可传空字符串"];`

### A.6 关闭广告（原文）

> 在部分原生广告实现场景中，您可以在触发关闭回调协议中，我们需要将被关闭的原生信息流广告移除。

```objc
-(void) didTapCloseButtonInAdView:(ATNativeADView*)adView placementID:(NSString*)placementID extra:(NSDictionary *)extra {
    [self.adView removeFromSuperview];
    [self.adView destroyNative];
    self.adView = nil;
}
```

## B. [直接] 自渲染广告注意事项 ★ 最关键页面

- URL：https://help.takuad.com/docs/5TawUxxP
- 标题：自渲染广告注意事项-Taku | 帮助中心　|　页面标注最近修改：2025-01-11　|　状态：**已读全文**

### B.1 关于广告素材对象（原文）

> 此因部分广告平台不一定存在所有的素材信息，导致您获取值时可能会出现值为空的情况。此时，您需要**关注展示成功的代理回调**，如果**没有触发到展示成功的回调**，可能被广告平台判断为无效的展示，需要您检查UI素材是否添加，或重新设计样式布局以满足成功展示的要求。

```objc
// Native ads displayed successfully
// 展示成功的代理回调
- (void)didShowNativeAdInAdView:(ATNativeADView *)adView
                    placementID:(NSString *)placementID
                          extra:(NSDictionary *)extra;
```

### B.2 获取并处理 mediaView（原文）

```objc
    // 获取mediaView
    UIView *mediaView = [nativeADView getMediaView];
    if (mediaView) {
        // 通常有视频内容时无需绑定mediaView到点击事件，部分平台甚至不允许添加
        //[clickableViewArray addObject:mediaView];
        mediaView.frame = CGRectMake(0, kNavigationBarHeight + 150.0f, kScreenW, kScreenH - kNavigationBarHeight - 150);
        // 添加mediaView
        [selfRenderView addSubview:mediaView];
    }
    ......
    [nativeADView registerClickableViewArray:clickableViewArray];
```

> 请执行上述获取mediaView操作，是否有返回值由广告平台确定。
>
> 当您没有获取mediaView，控制台中会出现以下警告，触发以下警告我们会进行自动兜底渲染，如您发现和自己布局的代码有出入时，请检查控制台的日志信息。
> `The current integration is wrong, Please follow the document to integrate.`
> 出现上述集成错误的可能原因有：没有调用loadPrepareInfo、没有调用getMediaView、广告offer为模版广告
>
> 若不希望添加mediaView，此时，您要关注广告展示后，根据是否有展示成功的回调，来判断是否为有效展示，如未收到回调，则需要您进行添加，然后再次观察是否展示成功。

### B.3 自定义广告平台 logo（原文）

> 因要求，Taku SDK 6.2.95 版本之后内部会在自渲染原生广告视图内添加logo视图。
>
> 当以下第2、3、4设置且生效后，会覆盖第1的设置。

```objc
1.初始化SDK后调用设置偏好位置：
    [ATAPI sharedInstance].preferredAdLogoPosition = ATAdLogoPositionBottomRightCorner;
2.当素材中的logoUrl或logoImage都有值时，您可通过以下API来调整其具体位置：
    config.logoViewFrame = CGRectMake(<#CGFloat x#>, <#CGFloat y#>, <#CGFloat width#>, <#CGFloat height#>);
3. // Masonry方式 ... 请在渲染广告之后调用
    [nativeADView.logoImageView mas_remakeConstraints:^(MASConstraintMaker *make) {
        make.right.bottom.mas_equalTo(nativeADView).mas_offset(-10);
        make.width.height.mas_equalTo(20);
    }];
    [nativeADView setNeedsLayout];
    [nativeADView layoutIfNeeded];
4. 若素材offer中logoUrl或logo有值时，则可以通过SelfRenderView中布局进行设置
    if (self.nativeAdOffer.nativeAd.logoUrl.length) { ... sd_setImageWithURL ... }
    else if (self.nativeAdOffer.nativeAd.logo) { self.logoImageView.image = self.nativeAdOffer.nativeAd.logo; }
    else { // 如果都为空，那么可以手动根据平台编号设置一个
        if (self.nativeAdOffer.networkFirmID == 15) {//CSJ
            self.logoImageView.image = [UIImage imageNamed:@"tt_ad_logo_new"];
        }
    }
```

> 若您未设置自定义布局，TopOn SDK内部会根据 [ATAPI sharedInstance].preferredAdLogoPosition; 来设置一片固定大小的正方形区域来展示logo（可能导致样式拉伸，此时建议使用上面布局代码设置一下）。
> 对于部分素材，广告平台logo可能会显示在mediaView中。

> 我们建议您不要隐藏广告平台提供的logo图片，因为可能违反广告平台原生广告规范，从而影响您的收益。

> 模版渲染不支持调整，自渲染广告平台logo素材在nativeAdOffer.nativeAd.logoUrl或nativeAdOffer.nativeAd.logo中。
> 第三方广告平台可能存在未返回logoUrl和logo素材，或者同一个广告平台，部分素材返回了，部分未返回的情况。

### B.4 UI 元素列表（原文，接入建议列为官方加粗）

| UI 物料 | 返回类型 | 说明 | 接入建议 |
|---|---|---|---|
| title | NSString | 广告标题 | **建议渲染** |
| mainText | NSString | 广告描述 | 可选 |
| ctaText | NSString | 广告CTA按钮文字 | 可选 |
| advertiser | NSString | 广告主名称 | 可选 |
| iconUrl | NSString | 广告图标url | **建议渲染** |
| logoUrl | NSString | 广告平台logo标识url | **需要渲染(参考上面logoView说明)** |
| imageUrl | NSString | 大图url | **建议渲染(原生横幅样式需参考展示曝光是否回调)** |
| imageList | NSArray | 图片数组 | 可选 |
| mainImageWidth / mainImageHeight | CGFloat | 大图宽度/高度 | 无 |
| icon | UIImage | 广告图标图片 | **建议渲染** |
| logo | UIImage | 广告平台logo图片 | **需要渲染(参考上面logoView说明)** |
| mainImage | UIImage | 大图图片 | **建议渲染(原生横幅样式需参考展示曝光是否回调)** |
| isVideoContents | BOOL | 是否为视频广告 | 无 |
| videoUrl | NSString | 视频url | **获取getMediaView添加到视图** |
| videoDuration / videoAspectRatio / interactionType / mediaExt / source | — | — | 无 |
| rating / commentNum / appSize / appPrice | — | — | 可选 |
| domain | NSString | 域名（仅Yandex平台支持） | **需要渲染** |
| warning | NSString | 警告（仅Yandex平台支持） | **需要渲染** |

> 视频广告是通过mediaView播放视频，您可以通过以下API获取。一部分广告平台在mediaView中显示他们的coverImage，一部分会同时展示mediaView与imageView。
> 部分广告平台视频播放完毕后，会出现一个遮罩层位于mediaView中。此时可能会出现UI拉伸的情况，且目前广告平台不支持设置此遮罩位置和大小，您可能需要重新设计以避免该遮罩拉伸的情况。

### B.5 原生广告高度与传入的值不匹配处理方案（原文）

```objc
- (void)didShowNativeAdInAdView:(ATNativeADView*)adView placementID:(NSString*)placementID extra:(NSDictionary*)extra {
    //到这里说明原生视图已经didMoveToWindow了，高度和实际传入不匹配是因为对于聚合的广告源，不一定每次返回的素材都满足传入的尺寸导致
    //因此需要额外根据素材实际来调整
    //略微延迟(可调整)获取宽高，设置回容器
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CGFloat trueWidth = adView.frame.size.width;
        CGFloat trueHeight = adView.frame.size.height;
        //添加您设置视图size的代码
    });
}
```

### B.6 广告平台规范要求案例（原文）

> 4.1 穿山甲信息流广告
> - 穿山甲需要渲染 titleLabel 或 textLabel
> - 穿山甲至少需要渲染一张图片，即需要渲染 iconImageView 或 mainImageView 或 mediaView
> - 穿山甲的AdLogo一定要显示
>
> ATImageLoader：SDK提供的，用于显示网络图片（可选）　方法：`loadImageWithURL`，参数 `(NSURL URL)`，说明：显示网络图片 URL：网络图片url

> 该页仅列穿山甲一例，其余平台未单列。

## C. [直接] iOS 常见问题

- URL：https://help.takuad.com/docs/wLmoer
- 标题：iOS-Taku | 帮助中心　|　状态：**已读全文**

> ● 原生自渲染信息流点击没有反应。
> 答：请检查以下几个步骤：
> 1. 注册点击事件的控件：确保不要将父视图和 `dislikeButton` 注册到点击事件中，以免点击关闭广告时也触发点击效果。
> 2. 绑定视图控件：确保正确绑定自渲染视图与 SDK 内部视图控件之间的关系。
> 3. 调用渲染视图方法：确保已经调用了渲染视图的方法以正确显示广告内容。

> ● 原生广告展示数据异常。
> 答：广告平台对广告展示素材有特定要求。…… 1. 素材要求：确保原生广告的素材符合广告平台的展示要求。 2. MediaView 检查：对于模板广告，广告返回对象中会包含 MediaView。请确保 MediaView 能够正常显示广告内容。

> ● 广告加载不完整，图片或视频显示不出来。
> 答：这个问题可能是因为应用未启用 NSAppTransportSecurity。（`NSAllowsArbitraryLoads = true`）

> （关于展示失败回调）查看代理中的展示失败回调（注意：横幅广告和原生信息流广告可能没有该回调）。

## D. [子代理] 其余官方页面与修订版本差异（后台调研子代理直连抓取，2026-11-28）

### D.0 同一 URL 存在两个修订版本（重要）

| 页面 | 缓存版（主代理经全文抓取工具读到） | 直连最新版（子代理读到） |
|---|---|---|
| 原生广告 JDKIwh | 标注"最近修改 2026-04-01"；含"通过 nativeAd 的 isExpressAd 方法判断…"、"注意：优量汇平台不管是视频广告还是图片广告都会返回该值"、"## 5. 关闭广告"、"## 6. API说明" | `update_time` = 2026-08-20；共 5 节（集成建议 / 加载广告 / 展示广告 / **销毁广告** / API说明）；Demo 文件名与当前 GitHub Demo 一致；已删除 `isExpressAd` 判断句与"优量汇"注释 |
| 自渲染注意事项 5TawUxxP | 标注"最近修改 2025-01-11"；UI 表：`advertiser` 可选、`logoUrl` **需要渲染**；章节号 4 / 4.1 | 标注"最近修改 2025-10-10"；UI 表：`advertiser` 条件必选（Yandex 平台必选）、`logoUrl` **必选**、`domain`/`warning` 条件必选（Yandex 平台必选）；章节号 5 / 5.1；**同样只列穿山甲一例，页面不完整** |

两版在以下关键点上一致：取 offer 消费一条缓存；关闭按钮无需注册点击；mediaView 通常不加入点击注册；未调用 loadPrepareInfo / getMediaView / offer 为模板 → SDK 警告并"自动兜底渲染"；SDK 自 6.2.95 起添加 logo 且建议不要隐藏；穿山甲三条硬性要求。

主文档最新版 §4 逐字：

```objc
## 4. 销毁广告
- (void)removeAd {
    if (self.adView && self.adView.superview) {
        [self.adView removeFromSuperview];
    }
    [self.adView destroyNative];
    self.adView = nil;
    // 自渲染及时销毁offer
    [self.selfRenderView destory];
    self.selfRenderView = nil;
}
```

主文档最新版 §5 API 说明的链接：ATAdManager `/docs/qZudNB3A`；ATAdManager (Native) `/docs/qO4MPrhr`；ATAdLoadingDelegate `/docs/nhGevipl`；ATNativeADDelegate `/docs/LVsNGFiS`；ATSDKGlobalSetting `/docs/7heknAVK`；ATNativeADConfiguration `/docs/CVEBNvo8`；ATNativeAdOffer `/docs/zwRD32ql`；ATNativeADView `/docs/hfaqMR61`；ATNativePrepareInfo `/docs/EtpyMjsI`；ATNativeSelfRenderView `/docs/zeravPsO`（页面注明"是 Demo 中的示例，是自定义内容，非 SDK 的一部分"）。

### D.1 文档与 6.5.84 头文件的差异（子代理本地交叉核对）

| 项 | 官方文档 | 6.5.84 头文件 |
|---|---|---|
| `ATNativeAdOffer.nativeAd` 类型 | API 页写 `ATNativeAd *` | `id <ATNativeMaterialProtocol>`（迁移指南：SDK ≥ 6.4.94 起变更） |
| `setBaiduTemplateRenderingAttribute:` | ATAdManager (Native) 页有声明 | **不存在** |
| `didActRewardCompleteInAdView:` / `didActRewardTimerUpdateInAdView:` | ATNativeADDelegate 页未列 | 存在（仅百度行为激励） |
| 渲染方法 | 排查指引页出现 `rendererWithNativeAdView:selfRenderView:adInfo:` | **不存在**；正确为 `rendererWithConfiguration:selfRenderView:nativeADView:` |
| `setDeniedUploadInfoArray:` | 隐私页写 `[[ATAPI sharedInstance] setDeniedUploadInfoArray:…]` | 在 `ATAPI` 上已 `DEPRECATED`，应使用 `[ATSDKGlobalSetting sharedManager] setDeniedUploadInfoArray:` |
| 头文件有而文档未列 | — | `ATNativeADConfiguration.adChoicesViewOrigin`、`ATNativePrepareInfo.priceLabel/sponsorLabel`、`ATNativeADView.updateVoiceBtnHidden:/getActReawrdRemainTime`、`kATExtraInfoMediaViewFrameKey`、`kATADDelegateExtraNetworkNameKey` 等 |

### D.2 iOS v6.5.xx SDK 迁移指南（https://help.takuad.com/docs/1EeNDDyJ ）

> 本文档提供了从旧版(SDK < 6.4.94)迁移到新版(SDK >= 6.4.94)的详细指南。
> `#import <AnyThinkNative/AnyThinkNative.h>` → `#import <AnyThinkSDK/AnyThinkSDK.h>`
> 旧版 `@property(nonatomic, readonly) ATNativeAd *nativeAd;` → 新版 `@property(nonatomic, readonly) id <ATNativeMaterialProtocol> nativeAd;`
> 检查所有使用 `nativeAdOffer.nativeAd.appSize` 的代码，将接收该值的变量类型从 `NSInteger` 改为 `NSString *`
> 【动态库变更】您需要在 General -> Frameworks,Libraries,and Embedded Content 中将 `AnyThinkSDK.xcframework`、`SmartdigimktSDK.xcframework` 的 Embed 修改为 Embed& Sign

### D.3 回调信息说明（SDK ≥ 6.3.61）（https://help.takuad.com/docs/pGEB4p ，update_time 2026-11-27）

> 本文档对应的SDK版本为 >=6.3.61，如果您当前版本低于6.3.61，建议您更新SDK。
> 方式一：实现广告事件协议方法，包括 ATAdLoadingDelegate、ATBannerDelegate、ATInterstitialDelegate、ATNativeADDelegate、ATRewardedVideoDelegate 和 ATMediaVideoDelegate。可以通过这些方法中的 extra 参数获取回调信息。
> 方式二：在展示广告前，使用 ATAdManager 的单例对象方法查询缓存，从返回的字典数组中获取信息。包括 `getInterstitialValidAdsForPlacementID`、… 和 `getNativeValidAdsForPlacementID` 等方法。**使用此方式获取信息，广告位必须加载成功且内存中存在有效的广告缓存**。

| 字段名称 | 类型 | Extra 参数对应的 Key | 说明（原文） |
|---|---|---|---|
| network_firm_id | int | kATADDelegateExtraNetworkFirmIdKey | 获取广告平台对应的ID，用于区分广告平台。参考广告网络ID表 |
| adsource_id | String | kATADDelegateExtraAdSourceIdKey | 获取广告源ID |
| adsource_index | int | kATADDelegateExtraPriorityKey | 当前广告源在当前执行的 Waterfall 中的排名（从0开始） |
| adsource_price | double | kATADDelegateExtraAdSourcePriceKey | 获取预估eCPM（常规广告源为手动填写的eCPM价格，竞价广告源为实时竞价价格）。货币单位可通过 currency 获取，精度可通过 precision 获取 |
| adsource_isheaderbidding | int | kATADDelegateExtraIsHeaderBiddingKey | 是否为header bidding广告源。1：是，2：否 |
| id | String | kATADDelegateExtraIDKey | 获取每次**广告展示**生成的唯一ID |
| publisher_revenue | double | kATADDelegateExtraPublisherRevenueKey | 获取本次展示带来的收益。单位可通过 currency 获取，精度可通过 precision 获取 |
| currency | String | kATADDelegateExtraCurrencyKey | 获取货币单位，例如："USD" |
| country | String | kATADDelegateExtraCountryKey | 获取国家代码，例如："CN" |
| adunit_id | String | kATADDelegateExtraAdunitIDKey | 获取SDK广告位ID |
| adunit_format | String | kATADDelegateExtraFormatKey | 获取广告类型，包括："Native"、"RewardedVideo"、"Banner"、"Interstitial"、"Splash" |
| precision | String | kATADDelegateExtraPrecisionKey | "publisher_defined"：后台定义的eCPM；"estimated"：启用自动价格后基于历史数据计算；"exact"：实时竞价的eCPM（Meta除外）；"ecpm_api"：仅 Meta |
| network_type | String | kATADDelegateExtraNetworkTypeKey | "Network"：第三方广告平台；"Cross_Promotion"：交叉推广；"Adx"：暂不支持 |
| network_placement_id | String | kATADDelegateExtraNetworkPlacementIDKey | 获取网络广告位ID |
| ecpm_level | int | kATADDelegateExtraECPMLevelKey | 广告源的eCPM等级 |
| segment_id | int | kATADDelegateExtraSegmentIDKey | 获取流量分组ID |
| scenario_id | String | kATADDelegateExtraScenarioIDKey | 获取广告场景ID。**仅激励视频和插屏广告支持** |
| ad_source_type | int | kATADDelegateExtraADSourceTypeKey | 真实的广告源类型（SDK >= v6.4.92）0: Native，1: Rewarded，2: Banner，3: Interstitial，4: Splash |
| req_id | String | kATADDelegateExtraRequestIDKey | 聚合SDK当次请求ID |

（另有 channel / sub_channel / custom_rule / abtest_id / ext_info / placement_type / shared_placement_id / user_load_extra_data 等字段，略。）
示例 JSON：`"publisher_revenue": "0.0015", // 每次展示产生的收益`。

### D.4 三方收益回传

- SDK v6.4.12 以上（https://help.takuad.com/docs/rgJOQXRU ）：

> 我们推荐在**广告展示收益回调**的代理中上报收入数据：
> `/// 获得展示收益` `- (void)didRevenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra`

- SDK v6.4.12 以下（https://help.takuad.com/docs/dNYOz33P ）：推荐在**广告展示回调**中上报（原生：`didShowNativeAdInAdView: placementID: extra:`）。
- 官方**未说明**：是否需后台开启、是否会重复回调、SDK 具体触发时刻。

### D.5 隐私与合规

集成（https://help.takuad.com/docs/zODjLF ）：

> 从iOS14.5开始，只有在获得用户明确许可的前提下，应用才可以访问用户的IDFA数据并向用户投放定向广告。
> 在iOS 15及以上版本时，只有在应用程序状态为 `UIApplicationStateActive` 时，调用此API才会提示授权。
> ⚠️ 重要（合规必读）初始化方法的调用必须同时满足以下三条，缺一不可：1. 在用户同意隐私政策之后调用。2. 不要在应用启动阶段提前调用。禁止放在 `application:didFinishLaunchingWithOptions:`、`viewDidLoad` 等启动路径上。3. 作为广告加载（load）的前置步骤。…可重复调用：初始化是幂等的…
> `setLogEnabled:` 会输出 IDFA 与设备信息，仅用于集成调试。请用 `#if DEBUG` 包裹，禁止带入 Release 包。
> SKAdNetwork IDs：请您回到上文中打开的"SDK下载中心"网页，将"SKAdNetwork IDs代码"栏目中所列出的内容添加至您的Info.plist文件中

隐私合规指南（https://help.takuad.com/docs/ByIf1V ，"2026年10月30日更新版"）：

> 1、Taku SDK 的初始化请在用户同意 App 隐私政策/声明后进行…如果用户不同意《隐私政策》授权，则不能调用初始化接口。
> 七、广告一键关闭　App在向用户展示广告和信息弹窗，或者用户在浏览广告和信息弹窗过程中，都需要存在"关闭 "X"或者"跳过"按钮，并且点击后立即关闭广告展示。开发者使用自渲染方式展示广告时，请务必保证具备广告关闭选项且保证一键关闭，可参考以下说明进行配置，开发者需要在收到相关回调时主动移除广告
> 九、自渲染广告需明确广告来源标识　1. 开发者在使用广告自渲染功能时，应当清晰标明 Taku 广告来源，保证广告内容和广告样式合法合规，不得自行更改、调整 Taku 提供的广告内容和广告样式，包括但不限于重叠展示广告、更改广告元素、调整点击热区范围、配置虚假按钮等可能影响用户体验、诱导用户点击的所有违规行为，否则由此带来的后果，由开发者自己负责。
> 开发者使用自渲染方式展示广告时，请务必保证广告中有明确的广告字样和广告来源标识

隐私政策&数据收集（https://help.takuad.com/docs/Z3iFdy ）：`setDeniedUploadInfoArray:`（限制上报字段）、`setPersonalizedAdState:`（个性化推荐开关）。

Privacy Manifest：**官方说明未找到**（20+ 页面无命中）；本地产物事实见 `sdk-6.5.84-native-headers.txt`（AnyThinkSDK 6.5.84 含 `PrivacyInfo.xcprivacy`）。

### D.6 版本信息（CocoaPods trunk，子代理查询）

| 版本 | 发布时间 (UTC) |
|---|---|
| **6.5.84（本项目在用）** | 2026-10-13 |
| 6.5.90 / 6.5.91 | 2026-09-23 / 2026-10-21 |
| 6.5.85 / 6.5.92（6.5.x 最高） | 2026-11-09 |
| 6.6.10 / 6.6.11 / 6.6.12 / 6.6.20（全系列最高） | 2026-10-20 / 10-29 / 11-20 / 11-17 |

- podspec `platforms.ios = "10.0"`；共 329 个版本。
- **官方 changelog 未找到**（帮助中心文档树无更新日志页；podspec homepage 指向的 GitHub 仓最后 push 2022-07）。
- 各 Adapter 在 CDN 上存在更新版本（如 Gromore 7.8.1.2.2.0、GDT 4.16.12.2.x、KS 5.10.20.1.2.x），**与 6.5.84 的兼容性未核实**，本专项不升级。

### D.7 各平台文档中的 Native 相关说明

| 平台 | 页面 | 逐字 |
|---|---|---|
| 广告类型对应关系 | https://help.takuad.com/docs/SfGJi6 （2026-11-06） | 穿山甲：信息流 / Draw信息流 → 原生广告；优量汇：信息流广告 / 详情页插入广告 / 视频贴片广告 / 沉浸式视频流广告 → 原生（iOS≥v5.7.72）；快手：Draw视频广告 / 信息流 → 原生；百度：信息流（智能优选-选优选模板）/ 信息流（返回元素）/ 竖版视频 → 原生（iOS≥v5.7.90）；Sigmob：原生广告 → 原生（iOS≥v5.7.80）；泛连：Native → 原生（Taku SDK ≥6.5.52）。**Taku ADX / 美数 / 章鱼 / 倍孜 / GroMore / AdGain / FSUnion 均未出现** |
| 聚合平台概况 | https://help.takuad.com/docs/2KR6QU | network_firm_id：腾讯广告 8、穿山甲 15、百度 22、快手 28、Sigmob 29、Pangle 50、Taku ADX 66、美数 93、倍孜 95、章鱼 96、泛连 97（GroMore / AdGain / FSUnion 不在表中） |
| 快手 | https://help.takuad.com/docs/cgS87Q | `Taku v6.2.95开始支持快手自渲染直播广告，在Taku后台原生广告位选择：信息流-自渲染，即可获取物料信息进行渲染` |
| Taku ADX | https://help.takuad.com/docs/0a2ZxO | `原生类型 | 可选"模板"和"自渲染"`；`模板渲染：无需开发者自己写代码布局…`；`自渲染：将广告内容交给开发者，由开发者自行进行布局。` |
| 泛连 | https://help.takuad.com/docs/YfG41D3N | 无原生/自渲染字样；`支持的SDK版本须是6.5.52及以上` |
| 穿山甲 / 优量汇 / 百度 / Sigmob / 章鱼 / 倍孜 / 美数 | — | 仅类型映射，无自渲染说明 |
| GroMore / AdGain / FSUnion | — | **官方文档未找到** |

结论：**官方没有"iOS 各平台 Native 自渲染/模板支持矩阵"**；Taku 后台在部分平台（ADX、快手、游可赢、Mintegral）提供按广告位选择"原生类型"的配置项。

### D.8 其他官方说明（销毁时机 / 渲染要求）

- https://help.takuad.com/docs/2fswPACC ：`资源释放：全局使用 NativeAd 实例时在应用退出时释放资源；与控制器绑定时在 dealloc 中调用ATNativeADView实例对象的destroyNative，自渲染还需要正确释放ATNativeAdOffer对象`；`不同平台渲染要求不同，需确保所有广告平台均能正常填充、展示并触发didShowNativeAdInAdView回调`；`激励、插屏、开屏、原生广告样式全局复用同一个 Ad 实例对象`。
- https://help.takuad.com/docs/5mKgmX21 ：`正确释放广告资源（destroyNative,ATNativeAdOffer=nil）`。

### D.9 Demo 代码自身瑕疵（子代理阅读结论，非官方说明）

- `SelfRenderVC.showAd` 里 `selfRenderView` 是局部变量，`self.selfRenderView` 全程未赋值 → `removeAd` 中的 `[self.selfRenderView destory]` 实际不生效。
- `AdCell.setAdView:` 对旧 adView 只做 `removeFromSuperview`，未调 `destroyNative`。
- 结论：Demo 不可逐行照搬，只能作为 API 用法参考。

### D.10 未能访问 / 未找到清单

| 项 | 状态 |
|---|---|
| 旧修订版主文档"6. API说明"表体 | 缓存版在标题处截断；新修订版表体已取得 |
| `/docs/GCybzJ`、`/docs/anHf9q`（文档内链） | 404 |
| iOS SDK 更新日志 | 未找到 |
| 各平台 Native 自渲染/模板支持矩阵 | 未找到 |
| 除穿山甲外各平台自渲染特殊要求、混合投放处理 | 未找到（注意事项页不完整） |
| GroMore / AdGain / FSUnion 官方文档 | 未找到 |
| Privacy Manifest 官方说明 | 未找到 |
| 收益回调是否需后台开启 / 是否重复 / 触发时刻 | 官方未明确 |
| `didShowNativeAdInAdView` 触发条件（可见性判定） | 官方未明确 |
| 同一 offer 重复渲染、同时持有多个 offer 的规则 | 官方未明确 |
| SDK 下载中心 https://app.takuad.com/m/sdk/download | 需登录，未访问 |
