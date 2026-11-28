//
//  AtNativeAdapter.m
//  flame_sdk_ios
//
//  Created by Flame on 2026/1/23.
//  Modified: 2026/3/17 - Added fullscreen mode support and sizeToFit parameter
//
// TK 平台源码宏隔离：TB 构建变体下整个文件置空，避免编译期 import AnyThink/TopOn
#import "AtNativeAdapter.h"
#import "AtNativeSelfRenderView.h"
#import "AtNativeMaterialSnapshotBuilder.h"
#import "AtNativeSelfRenderRequestContext.h"
#import "AtNativeSelfRenderRenderContext.h"
#import "AtNativeSelfRenderBinder.h"
#import "FlameErrorCode.h"
#import "FlameLogger.h"
#import "FlameAdRevenueInfo+Internal.h"


@implementation AtNativeAdapter {
    // ---- IOS-NATIVE-S1 自渲染模式状态 ----
    BOOL _selfRenderMode;                     // 经自渲染工厂创建时为 YES
    BOOL _destroyed;                          // 销毁守卫（D2 同构）
    ATNativeAdOffer *_heldOffer;              // 已消费未渲染的 Offer（强持有）
    AtNativeSelfRenderRequestContext *_materialSourceContext; // 产出当前素材的请求上下文（收益归属锚点）
    AtNativeSelfRenderRequestContext *_currentContext;        // 当前请求轮次
    NSMutableArray<AtNativeSelfRenderRequestContext *> *_drainingContexts; // 已失效等待排水的上下文
    // ---- IOS-NATIVE-S2 渲染期状态 ----
    AtNativeSelfRenderBinder *_binder;                        // 当前绑定（强持有至解绑/关闭/销毁）
    AtNativeSelfRenderRenderContext *_renderContext;          // 当前渲染轮次上下文
    NSHashTable<UIView *> *_boundRoots;                       // 已挂载宿主根视图（weak 表）
    NSMutableSet<NSString *> *_seenRevenueImpressionIds;      // 本素材轮次已转发的 impressionId（去重）
    BOOL _closeDelivered;                                     // 本轮 onAdClosed 恰一次
    // ---- D2 旧路径资源加固 ----
    ATNativeADView *_activeNativeADView;      // 当前展示用的 Taku 广告视图（destroyNative 归属锚点）
    BOOL _nativeViewDestroyed;                // destroyNative 幂等
}

@synthesize selfRenderSink = _selfRenderSink;
@synthesize material = _material;
@synthesize selfRenderMode = _selfRenderMode;

- (void)setSelfRenderSink:(id<FlameNativeSelfRenderEventSink>)selfRenderSink {
    _selfRenderSink = selfRenderSink;
    _selfRenderMode = (selfRenderSink != nil);
    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] selfRenderSink set → selfRenderMode=%d", _selfRenderMode]];
}

- (instancetype)initWithViewController:(UIViewController *)viewController
                         atPlacementId:(NSString *)atPlacementId
                              listener:(id<FlameNativeListener>)listener {
    self = [super init];
    if (self) {
        _viewController = viewController;
        _atPlacementId = [atPlacementId copy];
        _listener = listener;
        _renderType = FlameNativeRenderTypeSelfRender;
        _localExtra = [[NSMutableDictionary alloc] init];
        _selfRenderMode = NO;
        _destroyed = NO;
        _drainingContexts = [NSMutableArray array];
        _boundRoots = [NSHashTable weakObjectsHashTable];
        _seenRevenueImpressionIds = [NSMutableSet set];
    }
    return self;
}

- (void)loadWithWidth:(CGFloat)width
               height:(CGFloat)height {
    [self loadWithUserId:nil userCustomData:nil width:width height:height];
}

- (void)loadWithUserId:(NSString *)userId
        userCustomData:(NSString *)userCustomData
                 width:(CGFloat)width
                height:(CGFloat)height {
    // 1. 基础校验：广告位 ID
    if (self.atPlacementId == nil || self.atPlacementId.length == 0) {
        if (self.listener && [self.listener respondsToSelector:@selector(onAdError:desc:)]) {
            [self.listener onAdError:ERROR_CODE_INVALID_AD_PLACEMENT
                                desc:@"Invalid mapping for placementId"];
        }
        return;
    }

    // 2. 校验宽度和高度
    // isnan() 检查是否为非数字，isinf() 检查是否为无穷大
    if (width <= 0 || height < 0 || isnan(width) || isnan(height) || isinf(width) || isinf(height)) {
        if (self.listener && [self.listener respondsToSelector:@selector(onAdError:desc:)]) {
            NSString *errorDesc = [NSString stringWithFormat:@"Invalid ad size: %.2f x %.2f", width, height];
            [self.listener onAdError:ERROR_CODE_INVALID_PARAM
                                desc:errorDesc];
        }
        return;
    }

    // 3. 填充用户信息
    if (userId.length > 0) {
        self.localExtra[kATAdLoadingExtraUserIDKey] = userId;
    }
    if (userCustomData.length > 0) {
        self.localExtra[kATAdLoadingExtraUserDataKeywordKey] = userCustomData;
    }

    // 4. 填充尺寸信息 (TopOn 要求使用 NSValue 包装 CGSize)
    CGSize adSize = CGSizeMake(width, height);
    self.requestedAdSize = adSize;
    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] load size -> width: %.2f, height: %.2f", width, height]];
    [self.localExtra setObject:[NSValue valueWithCGSize:adSize]
                        forKey:kATExtraInfoNativeAdSizeKey];

    // 5. 添加 sizeToFit 参数，与 TopOn 原生用法保持一致
    [self.localExtra setObject:@(YES) forKey:kATNativeAdSizeToFitKey];
    [FlameLogger i:@"[AtNativeAdapter] Set kATNativeAdSizeToFitKey = YES"];

    // 6. load ad
    if (_selfRenderMode) {
        // 自渲染路径：每轮 load 一个独立请求上下文作为 load delegate，
        // 归属在创建时绑定（迟到回调随上下文失效被丢弃）
        [self invalidateCurrentContextWithReason:@"new load round"];
        _currentContext = [[AtNativeSelfRenderRequestContext alloc] initWithGeneration:0
                                                                                   owner:self
                                                                                    sink:self.selfRenderSink];
        [_drainingContexts addObject:_currentContext];
        [[ATAdManager sharedManager] loadADWithPlacementID:self.atPlacementId
                                                     extra:self.localExtra
                                                  delegate:_currentContext];
        return;
    }
    [[ATAdManager sharedManager] loadADWithPlacementID:self.atPlacementId extra:self.localExtra delegate:self];
}

- (BOOL)isLoading {
    if (self.atPlacementId.length == 0) return NO;
    ATCheckLoadModel *status = [[ATAdManager sharedManager] checkNativeLoadStatusForPlacementID:self.atPlacementId];
    return status ? status.isLoading : NO;
}

- (BOOL)isReady {
    if (self.atPlacementId.length == 0) return NO;
    return [[ATAdManager sharedManager] nativeAdReadyForPlacementID:self.atPlacementId];
}

- (void)showInContainer:(UIView *)container {
    if (!container) return;

    // 1. 确保在主线程执行所有 UI 操作
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![self isReady]) {
            [FlameLogger e:@"[AtNativeAdapter] Ad not ready"];
            return;
        }

        [self remove];
        [container layoutIfNeeded];

        // 获取 offer（消耗广告缓存）
        ATNativeAdOffer *offer = [[ATAdManager sharedManager] getNativeAdOfferWithPlacementID:self.atPlacementId
                                                                                        scene:@"default_scene"];

        if (!offer) {
            [FlameLogger e:@"[AtNativeAdapter] Failed to get native offer on show"];
            if ([self.listener respondsToSelector:@selector(onAdError:desc:)]) {
                [self.listener onAdError:ERROR_CODE_NO_OFFER desc:@"Failed to get offer when showing"];
            }
            return;
        }

        // 2. 获取容器尺寸
        CGFloat containerWidth = CGRectGetWidth(container.bounds);
        CGFloat containerHeight = CGRectGetHeight(container.bounds);
        if (containerWidth <= 0) {
            containerWidth = UIScreen.mainScreen.bounds.size.width;
        }
        if (containerHeight <= 0) {
            containerHeight = UIScreen.mainScreen.bounds.size.height;
        }

        // 3. 计算广告卡片尺寸：优先使用 load 阶段传入尺寸
        BOOL useRequestedSize = YES;
        CGFloat width = self.requestedAdSize.width;
        CGFloat height = self.requestedAdSize.height;

        // 兜底：若未提供请求尺寸，则使用固定卡片比例
        if (width <= 0 || height <= 0) {
            useRequestedSize = NO;
            width = containerWidth - 32.0;
            if (width <= 0) {
                width = containerWidth;
            }
            height = width * 9.0 / 16.0;
        }

        // 最后兜底，避免非预期尺寸导致渲染失败
        if (width <= 0) {
            width = UIScreen.mainScreen.bounds.size.width - 32.0;
        }
        if (height <= 0) {
            height = width * 9.0 / 16.0;
        }

        id<ATNativeMaterialProtocol> nativeMaterial = offer.nativeAd;
        BOOL materialIsExpress = nativeMaterial.isExpressAd || nativeMaterial.nativeAdRenderType == ATNativeAdRenderExpress;
        BOOL preferExpress = self.renderType == FlameNativeRenderTypeExpress;
        BOOL isExpressAd = materialIsExpress;

        CGFloat layoutWidth = width;
        CGFloat layoutHeight = height;
        if (isExpressAd) {
            // 模板广告尽可能使用更大的渲染尺寸，让广告内容展示更充分
            CGFloat availableWidth = containerWidth > 0 ? containerWidth : width;
            CGFloat expressWidth = nativeMaterial.nativeExpressAdViewWidth;
            CGFloat expressHeight = nativeMaterial.nativeExpressAdViewHeight;
            if (expressWidth > 0 && expressHeight > 0) {
                // 等比缩放至可用宽度（包含放大），使模板广告填满容器宽度
                CGFloat scale = availableWidth / expressWidth;
                layoutWidth = floor(availableWidth);
                layoutHeight = floor(expressHeight * scale);
            } else {
                // 无平台尺寸信息时使用可用宽度和请求高度
                layoutWidth = floor(availableWidth);
                // layoutHeight 保持请求值
            }
        }

        // 仅真实自渲染素材支持全屏布局；模板素材必须按平台模板尺寸展示。
        BOOL wantsFullScreen = (height >= containerHeight * 0.8);
        BOOL isFullScreenMode = wantsFullScreen && !isExpressAd;
        BOOL usePseudoFullScreenForExpress = wantsFullScreen && isExpressAd;

        NSString *sizeSource = useRequestedSize ? @"requested(load)" : @"fallback(container/screen)";
        NSString *renderTypeLabel = preferExpress ? @"Express" : @"SelfRender";
        NSString *actualRenderTypeLabel = materialIsExpress ? @"Express" : @"SelfRender";
        NSString *layoutModeLabel = isFullScreenMode ? @"FullScreen" : (usePseudoFullScreenForExpress ? @"PseudoFullScreen" : @"Card");
        [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] show size -> requested: %.2f x %.2f, layout: %.2f x %.2f, source: %@, mode: %@, preferredRenderType: %@, actualRenderType: %@",
            width, height, layoutWidth, layoutHeight, sizeSource, layoutModeLabel, renderTypeLabel, actualRenderTypeLabel]];
        [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] material info -> isExpressAd: %@, renderType: %ld, expressSize: %.2f x %.2f, adOfferInfo: %@",
                        materialIsExpress ? @"YES" : @"NO",
                        (long)nativeMaterial.nativeAdRenderType,
                        nativeMaterial.nativeExpressAdViewWidth,
                        nativeMaterial.nativeExpressAdViewHeight,
                        offer.adOfferInfo ?: @{}]];

        if (preferExpress != materialIsExpress) {
            [FlameLogger w:[NSString stringWithFormat:@"[AtNativeAdapter] Render type mismatch. preferred=%@, actualMaterial=%@. Rendering will follow actual material type.",
                            renderTypeLabel,
                            actualRenderTypeLabel]];
        }

        if (wantsFullScreen && isExpressAd) {
            [FlameLogger w:@"[AtNativeAdapter] Express native material does not support fullscreen layout. Using pseudo fullscreen wrapper with template card size."];
        }

        // 4. 配置原生广告
        ATNativeADConfiguration *config = [[ATNativeADConfiguration alloc] init];

        if (isExpressAd && usePseudoFullScreenForExpress) {
            // 模板广告全屏模式：使用容器完整尺寸，让广告内容铺满
            config.ADFrame = CGRectMake(0, 0, containerWidth, containerHeight);
            config.sizeToFit = YES;
        } else if (isExpressAd) {
            config.ADFrame = CGRectMake(0, 0, layoutWidth, layoutHeight);
            config.sizeToFit = YES;
        } else if (isFullScreenMode) {
            // 全屏模式：使用容器的完整尺寸
            config.ADFrame = CGRectMake(0, 0, containerWidth, containerHeight);
            CGFloat mediaWidth = containerWidth - 24;
            CGFloat mediaHeight = mediaWidth * 9.0 / 16.0;
            config.mediaViewFrame = CGRectMake(0, 0, mediaWidth, mediaHeight);
            config.sizeToFit = NO;
        } else {
            // 卡片模式：使用计算的卡片尺寸
            config.ADFrame = CGRectMake(0, 0, layoutWidth, layoutHeight);
            CGFloat mediaWidth = layoutWidth - 24;
            CGFloat mediaHeight = mediaWidth * 9.0 / 16.0;
            config.mediaViewFrame = CGRectMake(0, 0, mediaWidth, mediaHeight);
            config.sizeToFit = YES;
        }

        config.delegate = self;
        config.rootViewController = self.viewController;
        config.videoPlayType = ATNativeADConfigVideoPlayAlwaysAutoPlayType;

        // 设置logo位置（精确设置）
        if (!isExpressAd) {
            CGFloat adWidth = isFullScreenMode ? containerWidth : layoutWidth;
            CGFloat adHeight = isFullScreenMode ? containerHeight : layoutHeight;
            config.logoViewFrame = CGRectMake(adWidth - 50 - 12, adHeight - 50 - 12, 50, 50);
            // 设置logo位置偏好（部分平台使用）
            [ATAPI sharedInstance].preferredAdLogoPosition = ATAdLogoPositionBottomRightCorner;
        }

        // 5. 创建原生广告视图
        ATNativeADView *nativeADView = [[ATNativeADView alloc] initWithConfiguration:config
                                                                        currentOffer:offer
                                                                         placementID:self.atPlacementId];
        nativeADView.translatesAutoresizingMaskIntoConstraints = YES;
        // D2 加固：记录当前 Taku 广告视图（destroyNative 幂等锚点 + 回调归属校验）
        _activeNativeADView = nativeADView;
        _nativeViewDestroyed = NO;

        if (isExpressAd) {
            [offer rendererWithConfiguration:config selfRenderView:nil nativeADView:nativeADView];
        } else {
            AtNativeSelfRenderView *selfRenderView = [[AtNativeSelfRenderView alloc] initWithOffer:offer];

            UIView *mediaView = [nativeADView getMediaView];
            if (mediaView) {
                selfRenderView.mediaView = mediaView;
            }

            NSMutableArray *clickableViewArray = [NSMutableArray array];
            [clickableViewArray addObjectsFromArray:@[
                selfRenderView.iconImageView,
                selfRenderView.titleLabel,
                selfRenderView.textLabel,
                selfRenderView.ctaLabel,
                selfRenderView.mainImageView
            ]];
            [nativeADView registerClickableViewArray:clickableViewArray];

            ATNativePrepareInfo *prepareInfo = [ATNativePrepareInfo loadPrepareInfo:^(ATNativePrepareInfo *info) {
                info.textLabel = selfRenderView.textLabel;
                info.advertiserLabel = selfRenderView.advertiserLabel;
                info.titleLabel = selfRenderView.titleLabel;
                info.ratingLabel = selfRenderView.ratingLabel;
                info.iconImageView = selfRenderView.iconImageView;
                info.mainImageView = selfRenderView.mainImageView;
                info.logoImageView = selfRenderView.logoImageView;
                info.ctaLabel = selfRenderView.ctaLabel;
                info.dislikeButton = selfRenderView.dislikeButton;
                info.mediaView = selfRenderView.mediaView;
            }];
            [nativeADView prepareWithNativePrepareInfo:prepareInfo];
            [offer rendererWithConfiguration:config selfRenderView:selfRenderView nativeADView:nativeADView];
        }

        ATNativeADView *displayAdView = [nativeADView embededAdView] ?: nativeADView;
        UIView *rootDisplayView = displayAdView;

        [container.subviews makeObjectsPerformSelector:@selector(removeFromSuperview)];

        if (isFullScreenMode) {
            // 全屏模式：铺满整个容器
            displayAdView.frame = CGRectMake(0, 0, containerWidth, containerHeight);
            [container addSubview:displayAdView];
            [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] FullScreen layout: frame=(0, 0, %.0f, %.0f)", containerWidth, containerHeight]];
        } else if (usePseudoFullScreenForExpress) {
            UIView *wrapperView = [self expressPseudoFullScreenWrapperForAdView:displayAdView
                                                                   nativeMaterial:nativeMaterial
                                                                   contentWidth:layoutWidth
                                                                  contentHeight:layoutHeight
                                                                 containerWidth:containerWidth
                                                                containerHeight:containerHeight];
            [container addSubview:wrapperView];
            rootDisplayView = wrapperView;
            [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] Pseudo fullscreen layout: wrapper=(0, 0, %.0f, %.0f), card=%@",
                            containerWidth,
                            containerHeight,
                            NSStringFromCGRect(displayAdView.frame)]];
        } else {
            // 模板广告和普通卡片都走卡片布局，并允许 SDK 调整真实高度。
            displayAdView.frame = CGRectMake(0, 0, layoutWidth, layoutHeight);
            if (!isExpressAd) {
                [displayAdView sizeToFit];
            }

            CGFloat renderedWidth = CGRectGetWidth(displayAdView.frame) > 0 ? CGRectGetWidth(displayAdView.frame) : layoutWidth;
            CGFloat renderedHeight = CGRectGetHeight(displayAdView.frame) > 0 ? CGRectGetHeight(displayAdView.frame) : layoutHeight;

            // 水平和垂直都居中显示
            CGFloat originX = MAX((containerWidth - renderedWidth) / 2.0, 0.0);
            CGFloat originY = MAX((containerHeight - renderedHeight) / 2.0, 0.0);

            displayAdView.frame = CGRectMake(originX, originY, renderedWidth, renderedHeight);
            [container addSubview:displayAdView];
            [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] Card layout (centered): frame=(%.0f, %.0f, %.0f, %.0f), renderType: %@",
                            originX, originY, renderedWidth, renderedHeight, renderTypeLabel]];
        }

        self.currentAdView = rootDisplayView;

        if (!isExpressAd) {
            [self syncRenderedContentViewForAdView:displayAdView];
        }
        [rootDisplayView setNeedsLayout];
        [rootDisplayView layoutIfNeeded];
        [displayAdView setNeedsLayout];
        [displayAdView layoutIfNeeded];
    });
}

- (UIView *)expressPseudoFullScreenWrapperForAdView:(UIView *)adView
                                     nativeMaterial:(id<ATNativeMaterialProtocol>)nativeMaterial
                                       contentWidth:(CGFloat)contentWidth
                                      contentHeight:(CGFloat)contentHeight
                                     containerWidth:(CGFloat)containerWidth
                                    containerHeight:(CGFloat)containerHeight {
    // 模板广告全屏包装：优先填充，无法填充时居中显示
    UIView *wrapperView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, containerWidth, containerHeight)];
    wrapperView.backgroundColor = [UIColor clearColor]; // 透明背景，由调用端容器控制
    wrapperView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    // 计算广告最终尺寸和位置
    CGFloat finalWidth = contentWidth;
    CGFloat finalHeight = contentHeight;
    CGFloat originX = 0;
    CGFloat originY = 0;

    // 优先填充容器，当广告尺寸小于容器时才居中
    if (contentWidth >= containerWidth && contentHeight >= containerHeight) {
        // 广告能完全填充容器：铺满
        finalWidth = containerWidth;
        finalHeight = containerHeight;
        originX = 0;
        originY = 0;
        adView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [FlameLogger i:@"[AtNativeAdapter] Express pseudo fullscreen: fill mode (ad >= container)"];
    } else {
        // 广告无法完全填充：居中显示，上下左右间距均分
        originX = MAX((containerWidth - contentWidth) / 2.0, 0.0);
        originY = MAX((containerHeight - contentHeight) / 2.0, 0.0);
        adView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                                   UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] Express pseudo fullscreen: center mode, gaps -> left/right: %.0f, top/bottom: %.0f",
                        originX, originY]];
    }

    adView.frame = CGRectMake(originX, originY, finalWidth, finalHeight);
    [wrapperView addSubview:adView];

    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] Express pseudo fullscreen layout: adView frame=(%.0f, %.0f, %.0f, %.0f)",
                    originX, originY, finalWidth, finalHeight]];

    return wrapperView;
}

- (void)syncRenderedContentViewForAdView:(UIView *)displayAdView {
    if (!displayAdView || CGRectIsEmpty(displayAdView.bounds)) {
        return;
    }

    UIView *contentView = [self primaryRenderedSubviewInView:displayAdView];
    if (!contentView) {
        return;
    }

    CGRect targetBounds = displayAdView.bounds;
    if (![self shouldResizeRenderedSubview:contentView parentBounds:targetBounds]) {
        return;
    }

    [self resizeRenderedSubview:contentView toBounds:targetBounds logPrefix:@"[AtNativeAdapter] Synced primary rendered view"];

    UIView *currentView = contentView;
    NSInteger depth = 0;
    while (currentView.subviews.count == 1 && depth < 4) {
        UIView *childView = currentView.subviews.firstObject;
        if (!childView || CGRectIsEmpty(currentView.bounds)) {
            break;
        }

        if (![self shouldResizeRenderedSubview:childView parentBounds:currentView.bounds]) {
            currentView = childView;
            depth += 1;
            continue;
        }

        NSString *logPrefix = [NSString stringWithFormat:@"[AtNativeAdapter] Synced nested rendered view depth=%ld", (long)(depth + 1)];
        [self resizeRenderedSubview:childView toBounds:currentView.bounds logPrefix:logPrefix];
        currentView = childView;
        depth += 1;
    }
}

- (UIView *)primaryRenderedSubviewInView:(UIView *)view {
    UIView *candidate = nil;
    CGFloat maxArea = 0.0;

    for (UIView *subview in view.subviews) {
        if (subview.hidden || subview.alpha <= 0.01) {
            continue;
        }

        CGFloat area = CGRectGetWidth(subview.frame) * CGRectGetHeight(subview.frame);
        if (area > maxArea) {
            maxArea = area;
            candidate = subview;
        }
    }

    return candidate;
}

- (BOOL)shouldResizeRenderedSubview:(UIView *)subview parentBounds:(CGRect)parentBounds {
    if (!subview) {
        return NO;
    }

    CGFloat widthDelta = fabs(CGRectGetWidth(parentBounds) - CGRectGetWidth(subview.frame));
    CGFloat heightDelta = fabs(CGRectGetHeight(parentBounds) - CGRectGetHeight(subview.frame));
    return widthDelta > 1.0 || heightDelta > 1.0;
}

- (void)resizeRenderedSubview:(UIView *)subview toBounds:(CGRect)bounds logPrefix:(NSString *)logPrefix {
    subview.translatesAutoresizingMaskIntoConstraints = YES;
    subview.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    subview.frame = bounds;
    [subview setNeedsLayout];
    [subview layoutIfNeeded];

    [FlameLogger i:[NSString stringWithFormat:@"%@: class=%@ frame=%@",
                    logPrefix,
                    NSStringFromClass([subview class]),
                    NSStringFromCGRect(subview.frame)]];
}

#pragma mark - FlameNativeSelfRenderAdapterProtocol

- (FlameNativeAdMaterial *)material {
    return _material;
}

- (BOOL)prepareMaterial {
    if (_destroyed) {
        [FlameLogger w:@"[AtNativeAdapter] prepareMaterial ignored: destroyed"];
        return NO;
    }
    if (_material != nil) {
        [self notifySelfRenderFailure:ERROR_CODE_INVALID_STATE
                                 desc:@"prepareMaterial: a material is already held"];
        return NO;
    }
    // 消费恰好一条广告位缓存（此后不可归还）
    ATNativeAdOffer *offer = [[ATAdManager sharedManager] getNativeAdOfferWithPlacementID:self.atPlacementId
                                                                                    scene:@"default_scene"];
    if (offer == nil) {
        [self notifySelfRenderFailure:ERROR_CODE_NO_OFFER
                                 desc:@"prepareMaterial: no consumable offer in placement cache"];
        return NO;
    }

    // 严格自渲染：模板/未知渲染类型一律拒绝并释放 Offer（不静默切换，不自动取下一条）
    id<ATNativeMaterialProtocol> nativeAd = offer.nativeAd;
    ATNativeAdRenderType renderType = nativeAd.nativeAdRenderType;
    BOOL isExpress = nativeAd.isExpressAd || renderType == ATNativeAdRenderExpress;
    BOOL isSelfRenderKnown = (renderType == ATNativeAdRenderSelfRender) && !nativeAd.isExpressAd;
    if (isExpress || !isSelfRenderKnown) {
        [FlameLogger e:[NSString stringWithFormat:@"[AtNativeAdapter] offer rejected: strict self-render policy "
                           "(nativeAdRenderType=%ld, isExpressAd=%d)", (long)renderType, nativeAd.isExpressAd]];
        [self releaseHeldOffer:offer];
        [self notifySelfRenderFailure:ERROR_CODE_RENDER_TYPE_MISMATCH
                                 desc:@"offer is not a self-render material (express or unknown render type); "
                                      @"offer released, no fallback"];
        return NO;
    }

    // 素材快照（纯映射；nil 视为无有效素材）
    NSString *firmName = nil;
    if ([offer.adOfferInfo[@"network_name"] isKindOfClass:[NSString class]]) {
        firmName = offer.adOfferInfo[@"network_name"];
    }
    FlameNativeAdMaterial *snapshot = [AtNativeMaterialSnapshotBuilder snapshotFromMaterial:nativeAd
                                                                                     firmId:(NSInteger)offer.networkFirmID
                                                                                   firmName:firmName];
    if (snapshot == nil) {
        [self releaseHeldOffer:offer];
        [self notifySelfRenderFailure:ERROR_CODE_NO_MATERIAL
                                 desc:@"prepareMaterial: material snapshot could not be built"];
        return NO;
    }

    _heldOffer = offer;
    _materialSourceContext = _currentContext;
    _material = snapshot;
    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] material prepared: firmId=%ld title-holder=%@ multiImages=%lu",
                    (long)offer.networkFirmID, snapshot.title != nil ? @"YES" : @"NO",
                    (unsigned long)snapshot.imageUrlList.count]];
    return YES;
}

- (void)unbindMaterial {
    // S2：已渲染时同时拆除包装视图/destroyNative；宿主主动解绑不伪造 onAdClosed
    [self teardownRenderRound];
    [FlameLogger i:@"[AtNativeAdapter] unbindMaterial: held offer and snapshot released"];
}

- (void)releaseHeldOffer:(ATNativeAdOffer *)offer {
    // SDK 无 Offer 归还缓存接口：未渲染 Offer 只能作废（释放强引用）
    (void)offer;
}

- (void)notifySelfRenderFailure:(NSString *)code desc:(NSString *)desc {
    [FlameLogger e:[NSString stringWithFormat:@"[AtNativeAdapter] self-render failure: code=%@ desc=%@", code, desc]];
    [self.selfRenderSink selfRenderAdapterDidFailWithCode:code desc:desc];
}

- (void)setRenderType:(FlameNativeRenderType)renderType {
    _renderType = renderType;
}

- (void)destroy {
    // 1. 移除 UI
    [self remove];

    // 2. 断开所有引用
    _listener = nil;

    if (self.localExtra) {
        [self.localExtra removeAllObjects];
        _localExtra = nil;
    }

    _requestedAdSize = CGSizeZero;

    // D2 加固（不改变宿主回调语义）：按 SDK 生命周期要求释放原生广告视图资源，
    // destroyNative 幂等（原实现未调用 destroyNative，资源由 SDK 内部滞留）
    if (_activeNativeADView != nil && !_nativeViewDestroyed) {
        [_activeNativeADView destroyNative];
        _nativeViewDestroyed = YES;
        [FlameLogger i:@"[AtNativeAdapter] destroyNative called once on the active native AD view"];
    }
    _activeNativeADView = nil;

    // IOS-NATIVE-S1/S2：自渲染状态清理 + 请求上下文与渲染轮次失效
    [self teardownRenderRound];
    _selfRenderMode = NO;
    _destroyed = YES;
    for (AtNativeSelfRenderRequestContext *context in [_drainingContexts copy]) {
        [context invalidate];
    }
    [_drainingContexts removeAllObjects];
    _currentContext = nil;
    [_boundRoots removeAllObjects];

    // 3. 注意：TopOn 内部通常由 AdManager 管理，
    // 如果有特定的 Release 接口可在此调用，通常置空引用即可。
    _atPlacementId = nil;

}

- (void)remove {
    if (self.currentAdView) {
        [self.currentAdView removeFromSuperview];
        _currentAdView = nil;
    }
}

- (void)didFailToLoadADWithPlacementID:(NSString *)placementID error:(NSError *)error {
    if ([self.listener respondsToSelector:@selector(onAdError:desc:)]) {
        [self.listener onAdError:[NSString stringWithFormat:@"%ld", (long)error.code]
                                 desc:error.localizedDescription];
    }
}

- (void)didFinishLoadingADWithPlacementID:(NSString *)placementID {
    // offer会在showInContainer时才获取，避免不展示时浪费广告缓存
    if ([self.listener respondsToSelector:@selector(onAdLoaded)]) {
        [self.listener onAdLoaded];
    }
}

- (void)didClickNativeAdInAdView:(nonnull ATNativeADView *)adView placementID:(nonnull NSString *)placementID extra:(nonnull NSDictionary *)extra {
    if (![self isOwnAdView:adView]) {
        return;
    }
    if ([self.listener respondsToSelector:@selector(onAdClicked)]) {
        [self.listener onAdClicked];
    }
}

- (void)didShowNativeAdInAdView:(nonnull ATNativeADView *)adView placementID:(nonnull NSString *)placementID extra:(nonnull NSDictionary *)extra {
    if (![self isOwnAdView:adView]) {
        return;
    }
    if ([self.listener respondsToSelector:@selector(onAdShow)]) {
        [self.listener onAdShow];
    }
}

- (void)didEndPlayingVideoInAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (![self isOwnAdView:adView]) {
        return;
    }
    if ([self.listener respondsToSelector:@selector(onAdClosed)]) {
        [self.listener onAdClosed];
    }
    [self remove];
}

- (void)didCloseDetailInAdView:(ATNativeADView *)adView
                   placementID:(NSString *)placementID
                         extra:(NSDictionary *)extra{
    if (![self isOwnAdView:adView]) {
        return;
    }
    [FlameLogger i:@"[AtNativeAdapter] Detail page closed"];

    if ([self.listener respondsToSelector:@selector(onAdClosed)]) {
        [self.listener onAdClosed];
    }

    [self remove];
}

#pragma mark - 正确绑定关闭按钮回调

/// 原生广告点击了关闭按钮（真正的广告关闭事件）
- (void)didTapCloseButtonInAdView:(ATNativeADView *)adView
                       placementID:(NSString *)placementID
                             extra:(NSDictionary *)extra {
    if (![self isOwnAdView:adView]) {
        return;
    }
    [FlameLogger i:@"[AtNativeAdapter] Close button tapped"];

    // 触发关闭回调
    if ([self.listener respondsToSelector:@selector(onAdClosed)]) {
        [self.listener onAdClosed];
    }

    // 自动移除广告视图
    [self remove];
}

#pragma mark - IOS-NATIVE-S2: bind / render entry points

- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots {
    if (_destroyed) {
        [FlameLogger w:@"[AtNativeAdapter] bind ignored: destroyed"];
        return NO;
    }
    if (_material == nil || _heldOffer == nil) {
        [self notifySelfRenderFailure:ERROR_CODE_INVALID_STATE desc:@"bindMaterialWithSlots: no prepared material"];
        return NO;
    }
    if (_binder != nil) {
        [self notifySelfRenderFailure:ERROR_CODE_INVALID_STATE desc:@"bindMaterialWithSlots: material is already bound"];
        return NO;
    }
    if (self.selfRenderSink == nil) {
        return NO;
    }

    // A/B 类判定由 Binder 输出；渲染上下文在进入任何第三方调用前建立（同步回调重入防护）
    _renderContext = [[AtNativeSelfRenderRenderContext alloc] initWithOwner:self];
    _binder = [[AtNativeSelfRenderBinder alloc] initWithSlots:slots
                                                       offer:_heldOffer
                                                  placementID:self.atPlacementId
                                           rootViewController:self.viewController
                                              renderDelegate:_renderContext
                                                   renderId:_renderContext.renderId
                                            boundRootTester:^(UIView *rootView) {
        return [self->_boundRoots containsObject:rootView];
    }];

    // R2-A-FIX：Flame 受管关闭组件 → 适配器 → Impl 统一关闭入口（FLAME_USER_CLOSE）
    __weak typeof(self) weakSelf = self;
    _binder.userCloseHandler = ^{
        [weakSelf selfRenderBinderUserCloseRequested];
    };

    BOOL terminal = NO;
    BOOL ok = [_binder bindWithTerminalFailureOut:&terminal];
    if (!ok) {
        _binder = nil;
        if (terminal) {
            // B 类：渲染资源已创建后失败 → Offer/素材作废释放，实例回 Released（由 Impl 映射）
            _renderContext = nil;
            _heldOffer = nil;
            _materialSourceContext = nil;
            _material = nil;
            [_seenRevenueImpressionIds removeAllObjects];
            [FlameLogger e:@"[AtNativeAdapter] bind failed (terminal): offer invalidated"];
            [self.selfRenderSink selfRenderAdapterRenderDidFailTerminalWithCode:ERROR_CODE_RENDER_FAILED
                                                                           desc:@"bind failed after Taku render resources were created; the offer was invalidated"];
        } else {
            // A 类：未创建第三方资源 → 修正插槽后可重绑（不再次消费缓存）
            _renderContext = nil;
            [FlameLogger w:@"[AtNativeAdapter] bind failed (recoverable): no Taku resources created"];
            [self.selfRenderSink selfRenderAdapterRenderDidFailRecoverableWithCode:ERROR_CODE_INVALID_PARAM
                                                                              desc:@"slots failed runtime hierarchy validation; fix slots and rebind (no cache consumed)"];
        }
        return NO;
    }

    // 提交成功：登记宿主根视图，渲染轮次生效
    if (slots.adRootView != nil) {
        [_boundRoots addObject:slots.adRootView];
    }
    _closeDelivered = NO;
    [self.selfRenderSink selfRenderAdapterRenderDidCommit];
    return YES;
}

/// 关闭/解绑/销毁共用的渲染资源清理（幂等）
- (void)teardownRenderRound {
    if (_binder != nil) {
        [_binder teardown];
    }
    _binder = nil;
    [_renderContext invalidate];
    _renderContext = nil;
    if (_heldOffer != nil || _material != nil) {
        _heldOffer = nil;
        _materialSourceContext = nil;
        _material = nil;
        [_seenRevenueImpressionIds removeAllObjects];
    }
    _closeDelivered = NO;
}

#pragma mark - 渲染轮次上下文回调入口

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context didShowAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (context != _renderContext || _destroyed) { return; }
    [self.selfRenderSink selfRenderAdapterDidShowAd];
}

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context didClickAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (context != _renderContext || _destroyed) { return; }
    [self.selfRenderSink selfRenderAdapterDidClickAd];
}

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context didTapCloseAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (context != _renderContext || _destroyed) { return; }
    // 关闭流程：先完成资源清理（状态提交在 Impl），再通知 sink
    [self teardownRenderRound];
    [self.selfRenderSink selfRenderAdapterDidTapClose];
}

- (void)selfRenderBinderUserCloseRequested {
    if (self.selfRenderSink == nil || _destroyed || _renderContext == nil) { return; }
    // 与 PLATFORM_CLOSE 同款：先完成资源清理（状态提交在 Impl），再通知 sink 统一入口
    [self teardownRenderRound];
    [self.selfRenderSink selfRenderAdapterUserCloseRequested];
}

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context videoStartAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (context != _renderContext || _destroyed) { return; }
    [self.selfRenderSink selfRenderAdapterVideoStart];
}

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context videoEndAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (context != _renderContext || _destroyed) { return; }
    // D1：视频结束 ≠ 关闭，不自动移除
    [self.selfRenderSink selfRenderAdapterVideoEnd];
}

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context detailClosedAdView:(ATNativeADView *)adView placementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (context != _renderContext || _destroyed) { return; }
    // D1：落地页关闭 ≠ 关闭，不自动移除
    [self.selfRenderSink selfRenderAdapterDetailClosed];
}

- (void)adapterRenderContext:(AtNativeSelfRenderRenderContext *)context revenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_destroyed) { return; }
    // 归属：渲染轮次上下文 或 产出当前素材的请求上下文，二者其一即可
    BOOL attributed = (context == _renderContext) || (context == _materialSourceContext);
    if (!attributed) {
        [FlameLogger w:@"[AtNativeAdapter] render-channel revenue dropped by attribution contract"];
        return;
    }
    // 同一素材轮次按 impressionId 去重（多个独立有效展示各自保留；重复 ID 丢弃）
    NSString *impressionId = nil;
    if ([extra[kATADDelegateExtraIDKey] isKindOfClass:[NSString class]]) {
        impressionId = extra[kATADDelegateExtraIDKey];
    }
    if (impressionId.length > 0) {
        if ([_seenRevenueImpressionIds containsObject:impressionId]) {
            [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] duplicate revenue impressionId dropped: %@", impressionId]];
            return;
        }
        [_seenRevenueImpressionIds addObject:impressionId];
    }
    FlameAdRevenueInfo *info = [self buildRevenueInfoFromPlacementID:placementID extra:extra];
    if (info == nil) { return; }
    [self.selfRenderSink selfRenderAdapterRevenueDidArrive:info];
}

#pragma mark - D2: adView ownership check

- (BOOL)isOwnAdView:(ATNativeADView *)adView {
    if (_destroyed) {
        return NO;
    }
    if (adView == nil || _activeNativeADView == nil) {
        return NO;
    }
    if (adView == _activeNativeADView) {
        return YES;
    }
    // embededAdView 可能与创建对象不同指针：两者都视为本实例视图
    ATNativeADView *embedded = [_activeNativeADView embededAdView];
    if (embedded != nil && adView == embedded) {
        return YES;
    }
    [FlameLogger w:@"[AtNativeAdapter] dropped a foreign adView callback (ownership guard)"];
    return NO;
}

#pragma mark - 自渲染请求上下文管理

- (void)invalidateCurrentContextWithReason:(NSString *)reason {
    if (_currentContext == nil) {
        return;
    }
    [_currentContext invalidate];
    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeAdapter] request context invalidated: %@", reason]];
    // 保留在 _drainingContexts 中等待 SDK 迟到回调触发排水；容量有界（每次 load / destroy 时全量排水）
}

#pragma mark - 自渲染请求上下文回调入口

- (void)adapterDrainContext:(AtNativeSelfRenderRequestContext *)context {
    if (context == nil) {
        return;
    }
    [_drainingContexts removeObject:context];
}

- (void)adapterContext:(AtNativeSelfRenderRequestContext *)context didFinishLoadingADWithPlacementID:(NSString *)placementID {
    #if DEBUG
    NSLog(@"[FlameSDK][S2Diag] adapterContext:didFinishLoading match=%d ctx=%@ current=%@",
          context == _currentContext, context.requestId, _currentContext.requestId);
    #endif
    if (context != _currentContext) {
        [FlameLogger w:@"[AtNativeAdapter] load-success from a superseded context dropped"];
        [_drainingContexts removeObject:context];
        return;
    }
    [self.selfRenderSink selfRenderAdapterDidLoad];
}

- (void)adapterContext:(AtNativeSelfRenderRequestContext *)context didFailToLoadADWithPlacementID:(NSString *)placementID error:(NSError *)error {
    if (context != _currentContext) {
        [FlameLogger w:@"[AtNativeAdapter] load-failure from a superseded context dropped"];
        [_drainingContexts removeObject:context];
        return;
    }
    NSString *code = [NSString stringWithFormat:@"%ld", (long)error.code];
    [self.selfRenderSink selfRenderAdapterDidFailWithCode:code
                                                     desc:error.localizedDescription ?: @"native load failed"];
}

- (void)adapterContext:(AtNativeSelfRenderRequestContext *)context revenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra {
    // 收益归属契约（41 报告 §收益归属）：
    // - 仅当该上下文正是产出当前素材的那一轮（materialSourceContext）时才接受；
    // - 其余（过期轮次/其他实例）一律丢弃并记日志，不做"猜测归属"。
    if (context == nil || context != _materialSourceContext) {
        [FlameLogger w:[NSString stringWithFormat:@"[AtNativeAdapter] revenue dropped by attribution contract "
                            "(context match=%@, destroyed=%d)",
                            context == _materialSourceContext ? @"YES" : @"NO", _destroyed]];
        return;
    }
    if (_destroyed) {
        return;
    }
    FlameAdRevenueInfo *info = [self buildRevenueInfoFromPlacementID:placementID extra:extra];
    if (info == nil) {
        return;
    }
    [self.selfRenderSink selfRenderAdapterRevenueDidArrive:info];
}

- (nullable FlameAdRevenueInfo *)buildRevenueInfoFromPlacementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (extra == nil || placementID.length == 0) {
        return nil;
    }
    NSString *flameId = self.flamePlacementId ?: @"";
    NSNumber *revRaw = extra[kATADDelegateExtraPublisherRevenueKey];
    NSDecimalNumber *revenue = nil;
    if ([revRaw isKindOfClass:[NSNumber class]]) {
        // S3 收益治理：异常数值（NaN/Inf/负值）一律按"缺失"处理并告警，
        // 不进入公开收益回调（缺失收益与真实零收益可区分：revenue=nil vs 0）
        double dv = revRaw.doubleValue;
        if (isnan(dv) || isinf(dv)) {
            [FlameLogger w:@"[AtNativeAdapter] revenue dropped: NaN/Infinity from publisher_revenue"];
        } else if (dv < 0.0) {
            [FlameLogger w:[NSString stringWithFormat:@"[AtNativeAdapter] revenue dropped: negative publisher_revenue %f", dv]];
        } else {
            revenue = [NSDecimalNumber decimalNumberWithDecimal:revRaw.decimalValue];
        }
    }
    NSString *networkName = nil;
    if ([extra[kATADDelegateExtraNetworkNameKey] isKindOfClass:[NSString class]]) {
        networkName = extra[kATADDelegateExtraNetworkNameKey];
    }
    NSString *adFormat = nil;
    if ([extra[kATADDelegateExtraFormatKey] isKindOfClass:[NSString class]]) {
        adFormat = extra[kATADDelegateExtraFormatKey];
    }
    return [[FlameAdRevenueInfo alloc] initWithPlacementId:flameId
                                             networkFirmId:(NSInteger)[extra[kATADDelegateExtraNetworkFirmIdKey] integerValue]
                                                networkName:networkName
                                                   adFormat:adFormat ?: @"Native"
                                               impressionId:[extra[kATADDelegateExtraIDKey] isKindOfClass:[NSString class]] ? extra[kATADDelegateExtraIDKey] : nil
                                                  revenue:revenue
                                                 currency:[extra[kATADDelegateExtraCurrencyKey] isKindOfClass:[NSString class]] ? extra[kATADDelegateExtraCurrencyKey] : nil
                                                precision:[extra[kATADDelegateExtraPrecisionKey] isKindOfClass:[NSString class]] ? extra[kATADDelegateExtraPrecisionKey] : nil];
}

- (void)dealloc {
    for (AtNativeSelfRenderRequestContext *context in [_drainingContexts copy]) {
        [context invalidate];
    }
    [_drainingContexts removeAllObjects];
}

@end


