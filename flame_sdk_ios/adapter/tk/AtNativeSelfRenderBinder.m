//
//  AtNativeSelfRenderBinder.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S2
//

#import "AtNativeSelfRenderBinder.h"
#import "FlameLogger.h"

// 默认"广告"字样兜底标签 tag（挂在包装视图上，不触碰宿主根视图子树）
static NSInteger const kFlameAdBadgeTag = 20261128;

@interface AtNativeSelfRenderBinder () <UIGestureRecognizerDelegate>
@property (nonatomic, strong, nullable) UITapGestureRecognizer *flameCloseGesture;
@property (nonatomic, strong, readwrite) UIView *wrapperView;
@property (nonatomic, strong) FlameNativeAdRenderSlots *slots;
@property (nonatomic, strong) ATNativeAdOffer *offer;
@property (nonatomic, copy) NSString *placementID;
@property (nonatomic, weak) UIViewController *rootVC;
@property (nonatomic, weak) id<ATNativeADDelegate> renderDelegate;
@property (nonatomic, copy) NSString *renderId;
@property (nonatomic, copy) BOOL (^boundRootTester)(UIView *rootView);
@property (nonatomic, strong) ATNativeADView *nativeADView;
@property (nonatomic, strong, readwrite, nullable) UIView *sdkMediaView;
/// 本 Binder 实际挂进媒体插槽的那个 SDK 视图（重绑/清理时移除，防叠加）
@property (nonatomic, strong, nullable) UIView *mountedMediaView;
@property (nonatomic, strong) NSMutableSet<NSString *> *pendingImageTokens;
@property (nonatomic, assign) BOOL tornDown;
@end

@implementation AtNativeSelfRenderBinder

#pragma mark - 纯层级校验（A 类；无第三方副作用）

+ (BOOL)fl_isView:(UIView *)view descendantOf:(UIView *)ancestor {
    if (view == nil || ancestor == nil) { return NO; }
    UIView *cursor = view;
    while (cursor != nil) {
        if (cursor == ancestor) { return YES; }
        cursor = cursor.superview;
    }
    return NO;
}

+ (AtNativeBindValidationError)validateRuntimeHierarchy:(FlameNativeAdRenderSlots *)slots
                                  adRootAlreadyMounted:(BOOL)adRootAlreadyMounted {
    if (slots == nil) { return AtNativeBindValidationNilSlots; }
    if (slots.containerView == nil) { return AtNativeBindValidationMissingContainer; }
    if (slots.adRootView == nil) { return AtNativeBindValidationMissingAdRoot; }
    if (slots.containerView == slots.adRootView) { return AtNativeBindValidationRootEqualsContainer; }
    if (adRootAlreadyMounted) { return AtNativeBindValidationRootAlreadyBound; }
    if (slots.adRootView.bounds.size.width <= 0 || slots.adRootView.bounds.size.height <= 0) {
        return AtNativeBindValidationZeroSizeRoot;
    }
    [slots.adRootView layoutIfNeeded];
    // 弱插槽属性可为 nil：逐个判空追加（数组字面量遇 nil 会抛异常）
    NSMutableArray<UIView *> *slotted = [NSMutableArray array];
    UIView *nullableCandidates[10] = {};
    nullableCandidates[0] = slots.titleLabel;
    nullableCandidates[1] = slots.descLabel;
    nullableCandidates[2] = slots.ctaLabel;
    nullableCandidates[3] = slots.advertiserLabel;
    nullableCandidates[4] = slots.ratingLabel;
    nullableCandidates[5] = slots.iconImageView;
    nullableCandidates[6] = slots.mainImageView;
    nullableCandidates[7] = slots.mediaSlotView;
    nullableCandidates[8] = slots.dislikeButton;
    nullableCandidates[9] = slots.adMarkSlotView;
    for (NSInteger i = 0; i < 10; i++) {
        if (nullableCandidates[i] != nil) {
            [slotted addObject:nullableCandidates[i]];
        }
    }
    for (UIView *v in slotted) {
        if (![self fl_isView:v descendantOf:slots.adRootView]) {
            return AtNativeBindValidationSlotOutsideRoot;
        }
    }
    for (UIView *v in slots.multiImageViews) {
        if (v != nil && ![self fl_isView:v descendantOf:slots.adRootView]) {
            return AtNativeBindValidationSlotOutsideRoot;
        }
    }
    for (UIView *v in slots.clickableViews) {
        if (v != nil && ![self fl_isView:v descendantOf:slots.adRootView]) {
            return AtNativeBindValidationClickableOutsideRoot;
        }
    }
    return AtNativeBindValidationOk;
}

+ (nullable NSString *)validationDescription:(AtNativeBindValidationError)result {
    switch (result) {
        case AtNativeBindValidationNilSlots: return @"slots is nil";
        case AtNativeBindValidationMissingContainer: return @"containerView is required";
        case AtNativeBindValidationMissingAdRoot: return @"adRootView is required";
        case AtNativeBindValidationRootEqualsContainer: return @"containerView and adRootView must be different views";
        case AtNativeBindValidationZeroSizeRoot: return @"adRootView has zero size (complete layout before binding)";
        case AtNativeBindValidationSlotOutsideRoot: return @"a slotted view does not belong to the adRootView subtree";
        case AtNativeBindValidationClickableOutsideRoot: return @"a clickable view does not belong to the adRootView subtree";
        case AtNativeBindValidationRootAlreadyBound: return @"adRootView is already bound to another (or the same) ad instance";
        case AtNativeBindValidationOk: return nil;
    }
}

#pragma mark - Init

- (instancetype)initWithSlots:(FlameNativeAdRenderSlots *)slots
                        offer:(ATNativeAdOffer *)offer
                  placementID:(NSString *)placementID
           rootViewController:(UIViewController *)rootVC
               renderDelegate:(id<ATNativeADDelegate>)renderDelegate
                     renderId:(NSString *)renderId
              boundRootTester:(BOOL (^)(UIView *rootView))boundRootTester {
    self = [super init];
    if (self) {
        _slots = slots;
        _offer = offer;
        _placementID = placementID;
        _rootVC = rootVC;
        _renderDelegate = renderDelegate;
        _renderId = renderId;
        _boundRootTester = boundRootTester;
        _pendingImageTokens = [NSMutableSet set];
    }
    return self;
}

#pragma mark - Bind

- (void)fl_loadImageWithURL:(NSString *)urlString into:(UIImageView *)imageView {
    if (urlString.length == 0 || imageView == nil || _tornDown) { return; }
    NSURL *url = [NSURL URLWithString:urlString];
    if (url == nil) { return; }
    NSString *token = [[NSUUID UUID] UUIDString];
    [_pendingImageTokens addObject:token];
    __weak typeof(self) weakSelf = self;
    [[ATImageLoader shareLoader] loadImageWithURL:url completion:^(UIImage *image, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (strongSelf == nil || strongSelf->_tornDown) { return; }   // 解绑/关闭后旧回调不覆盖视图
            [strongSelf->_pendingImageTokens removeObject:token];
            if (image != nil && imageView.superview != nil) {
                imageView.image = image;
            }
        });
    }];
}

- (void)fl_bindImages {
    FlameNativeAdRenderSlots *slots = self.slots;
    // 重绑语义：先清空上一条广告的图，再按当前素材填充（UIImage 优先；URL 走
    // ATImageLoader 异步；不新增第三方库；不在主线程同步下载）
    slots.iconImageView.image = nil;
    slots.mainImageView.image = nil;
    for (UIImageView *iv in slots.multiImageViews) {
        if (iv != nil) { iv.image = nil; }
    }
    if (slots.iconImageView != nil && self.offer.nativeAd.icon != nil) {
        slots.iconImageView.image = self.offer.nativeAd.icon;
    } else if (slots.iconImageView != nil && self.offer.nativeAd.iconUrl.length > 0) {
        [self fl_loadImageWithURL:self.offer.nativeAd.iconUrl into:slots.iconImageView];
    }
    if (slots.mainImageView != nil && self.offer.nativeAd.mainImage != nil) {
        slots.mainImageView.image = self.offer.nativeAd.mainImage;
    } else if (slots.mainImageView != nil && self.offer.nativeAd.imageUrl.length > 0) {
        [self fl_loadImageWithURL:self.offer.nativeAd.imageUrl into:slots.mainImageView];
    }
    // 组图：与 imageUrlList 下标对齐；只填充宿主提供的视图
    NSArray<NSString *> *urls = self.offer.nativeAd.imageList ?: @[];
    NSArray<UIImageView *> *views = slots.multiImageViews ?: @[];
    NSUInteger count = MIN(urls.count, views.count);
    for (NSUInteger i = 0; i < count; i++) {
        UIImageView *iv = views[i];
        if (iv == nil) { continue; }
        [self fl_loadImageWithURL:urls[i] into:iv];
    }
}

- (BOOL)bindWithTerminalFailureOut:(BOOL *)isTerminalFailure {
    if (isTerminalFailure) { *isTerminalFailure = NO; }

    // 0. 运行期层级校验（A 类；未创建任何第三方资源）
    BOOL alreadyBound = self.boundRootTester ? self.boundRootTester(self.slots.adRootView) : NO;
    AtNativeBindValidationError validation = [AtNativeSelfRenderBinder validateRuntimeHierarchy:self.slots adRootAlreadyMounted:alreadyBound];
    if (validation != AtNativeBindValidationOk) {
        [FlameLogger e:[NSString stringWithFormat:@"[AtNativeBinder][%@] validation failed: %@", self.renderId, [AtNativeSelfRenderBinder validationDescription:validation]]];
        return NO;
    }

    FlameNativeAdRenderSlots *slots = self.slots;
    [slots.adRootView layoutIfNeeded];

    // 1. Taku 配置与广告视图（进入 B 类区域）
    ATNativeADConfiguration *config = [[ATNativeADConfiguration alloc] init];
    config.ADFrame = CGRectMake(0, 0, slots.adRootView.bounds.size.width, slots.adRootView.bounds.size.height);
    config.mediaViewFrame = CGRectMake(0, 0, slots.adRootView.bounds.size.width, slots.adRootView.bounds.size.height);
    config.delegate = self.renderDelegate;
    config.rootViewController = self.rootVC;
    config.sizeToFit = YES;
    config.videoPlayType = ATNativeADConfigVideoPlayAlwaysAutoPlayType;
    if (!CGRectIsEmpty(slots.logoFrame)) {
        config.logoViewFrame = slots.logoFrame;
    } else {
        CGFloat w = slots.adRootView.bounds.size.width;
        CGFloat h = slots.adRootView.bounds.size.height;
        config.logoViewFrame = CGRectMake(w - 50 - 8, h - 50 - 8, 50, 50);
    }

    ATNativeADView *nativeADView = [[ATNativeADView alloc] initWithConfiguration:config currentOffer:self.offer placementID:self.placementID];
    self.nativeADView = nativeADView;
    if (self.renderDelegate && [self.renderDelegate respondsToSelector:@selector(prepareWithNativePrepareInfo:)]) {
        // renderDelegate 为渲染轮次上下文；此处仅做归属预留（无操作）
    }

    // 2. MediaView：官方要求必须调用 getMediaView；图片广告同样可能返回
    UIView *mediaView = [nativeADView getMediaView];
    _sdkMediaView = mediaView;
    if (mediaView != nil && slots.mediaSlotView == nil) {
        // B 类：SDK 要求媒体承载但宿主未提供 → 清理 + Offer 作废
        [FlameLogger e:[NSString stringWithFormat:@"[AtNativeBinder][%@] SDK returned a media view but mediaSlotView is nil; offer invalidated", self.renderId]];
        [self teardown];
        if (isTerminalFailure) { *isTerminalFailure = YES; }
        return NO;
    }

    // 3. 包装视图组装（容器 → 包装视图 → 宿主根视图；默认"广告"字样兜底在包装层）
    UIView *wrapper = [[UIView alloc] initWithFrame:CGRectMake(0, 0, slots.containerView.bounds.size.width, slots.containerView.bounds.size.height)];
    wrapper.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.wrapperView = wrapper;

    // 4. 点击注册（仅宿主声明视图；不扩大热区；media/close 不在集合）
    NSMutableArray *clickables = [NSMutableArray array];
    for (UIView *v in slots.clickableViews) {
        if (v != nil) { [clickables addObject:v]; }
    }
    [nativeADView registerClickableViewArray:clickables];

    // 5. 素材组件绑定（仅绑定宿主提供的控件）
    ATNativePrepareInfo *prepareInfo = [ATNativePrepareInfo loadPrepareInfo:^(ATNativePrepareInfo *info) {
        info.titleLabel = slots.titleLabel;
        info.textLabel = slots.descLabel;
        info.ctaLabel = slots.ctaLabel;
        info.advertiserLabel = slots.advertiserLabel;
        info.ratingLabel = slots.ratingLabel;
        info.iconImageView = slots.iconImageView;
        info.mainImageView = slots.mainImageView;
        info.dislikeButton = slots.dislikeButton;
        // 官方要求：mediaView 必须绑定 getMediaView 返回的 SDK 管理视图本体
        // （曝光/视频追踪挂在它上面），宿主插槽仅承载挂载
        info.mediaView = _sdkMediaView ?: slots.mediaSlotView;
    }];
    [nativeADView prepareWithNativePrepareInfo:prepareInfo];

    // 6. 媒体视图先挂入宿主插槽（官方顺序：addSubview mediaView → renderer）。
    //    重绑时先移除上一轮挂进插槽的 SDK 媒体视图，防止新旧叠加/旧图残留。
    if (mediaView != nil) {
        for (UIView *sub in slots.mediaSlotView.subviews) {
            if (sub == _mountedMediaView) {
                [sub removeFromSuperview];
            }
        }
        mediaView.frame = slots.mediaSlotView.bounds;
        mediaView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [slots.mediaSlotView addSubview:mediaView];
        _mountedMediaView = mediaView;
    }

    // 7. 渲染提交（严格自渲染：selfRenderView = 宿主根视图）
    [self.offer rendererWithConfiguration:config selfRenderView:slots.adRootView nativeADView:nativeADView];

    // 8. 图片素材（UIImage 优先；URL 异步补载；组图下标对齐）
    [self fl_bindImages];

    // 9. 挂载链（官方口径）：renderer 已把宿主根视图收编进 nativeADView 内部
    //    （selfRenderView 被重父级化）。此处绝不把根视图从 nativeADView 中拽出
    //    —— 曝光/点击追踪挂在 nativeADView 上，拽出即剪断追踪链。
    //    只需把 nativeADView 装进包装视图并按 ADFrame 布局。
    nativeADView.frame = CGRectMake(0, 0, config.ADFrame.size.width, config.ADFrame.size.height);
    nativeADView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [wrapper addSubview:nativeADView];
    // 兜底"广告"字样：宿主未提供 adMarkSlotView 时，在包装层右上角添加
    // （必须在 nativeADView 之后添加以保证 z 序在最上；不遮挡宿主 Icon 区）
    if (slots.adMarkSlotView == nil) {
        UILabel *badge = [[UILabel alloc] initWithFrame:CGRectMake(CGRectGetWidth(wrapper.bounds) - 34.0, 6.0, 30.0, 14.0)];
        badge.tag = kFlameAdBadgeTag;
        badge.text = @"广告";
        badge.font = [UIFont systemFontOfSize:9];
        badge.textColor = [UIColor whiteColor];
        badge.backgroundColor = [[UIColor grayColor] colorWithAlphaComponent:0.75];
        badge.textAlignment = NSTextAlignmentCenter;
        badge.layer.cornerRadius = 2.0;
        badge.clipsToBounds = YES;
        badge.userInteractionEnabled = NO;
        [wrapper addSubview:badge];
    }
    CGRect rootFrame = slots.adRootView.frame;
    BOOL rootWasInContainer = (slots.adRootView.superview == slots.containerView);
    if (rootWasInContainer) {
        wrapper.frame = rootFrame;
    }
    [slots.containerView addSubview:wrapper];

    // R1 真机修复：Taku 渲染器按素材原生尺寸重排宿主根视图（1280×720 素材 → 根视图宽被拉到 1280），
    // 根视图在 378 宽 nativeADView 内左对齐越界：关闭按钮（x≈1248）/CTA/广告字样全部移出可视区
    // （ViewDiag 实证 hitTest=nil）。渲染提交后把根视图钉回其容器边界（宽度跟随、高度由宿主
    // Auto Layout 链自解），宿主约束链按容器宽重新求解，全部插槽回到可视区。
    {
        UIView *rootView = slots.adRootView;
        UIView *rootHost = rootView.superview;
        if (rootHost != nil && rootView.translatesAutoresizingMaskIntoConstraints == NO
            && [rootHost isDescendantOfView:nativeADView]) {
            [NSLayoutConstraint activateConstraints:@[
                [NSLayoutConstraint constraintWithItem:rootView attribute:NSLayoutAttributeLeading relatedBy:NSLayoutRelationEqual toItem:rootHost attribute:NSLayoutAttributeLeading multiplier:1.0 constant:0.0],
                [NSLayoutConstraint constraintWithItem:rootView attribute:NSLayoutAttributeTrailing relatedBy:NSLayoutRelationEqual toItem:rootHost attribute:NSLayoutAttributeTrailing multiplier:1.0 constant:0.0],
                [NSLayoutConstraint constraintWithItem:rootView attribute:NSLayoutAttributeTop relatedBy:NSLayoutRelationEqual toItem:rootHost attribute:NSLayoutAttributeTop multiplier:1.0 constant:0.0],
            ]];
        }
    }

    // R2-A-FIX：Flame 受管关闭交互（官方契约调查结论：官方组件绑定/顺序已完全合规仍被
    // 网络层"全卡片可点"规则劫持分类，故按优先级 B 由 Flame 管理独立合法的关闭交互）。
    // 1) 在宿主关闭组件上安装 Flame 自己的 tap 手势（FLAME_USER_CLOSE 捕获）；
    // 2) 将第三方注册在关闭组件与 ATNativeADView 上的 tap 手势 require-fail 指向 Flame 手势
    //    （官方公共仲裁 API requireGestureRecognizerToFail:，不移除任何第三方手势）；
    // 3) Flame 手势在 teardown 时准确移除（Flame 注册的事件只由 Flame 清理）。
    if (slots.dislikeButton != nil && self.userCloseHandler != nil) {
        [self fl_installManagedCloseInteractionOnButton:slots.dislikeButton inAdView:nativeADView];
    }

    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeBinder][%@] render committed: ADFrame=%@ media=%@ clickables=%lu rootWasInContainer=%@",
                    self.renderId, NSStringFromCGRect(config.ADFrame),
                    mediaView != nil ? @"YES" : @"NO",
                    (unsigned long)clickables.count,
                    rootWasInContainer ? @"YES" : @"NO"]];
    return YES;
}

- (instancetype)initWithTestConfiguration {
    return [self initWithSlots:nil offer:nil placementID:nil
              rootViewController:nil renderDelegate:nil renderId:@"test"
                boundRootTester:^BOOL(UIView *r){ return NO; }];
}

#pragma mark - R2-A-FIX Flame 受管关闭交互

- (void)fl_installManagedCloseInteractionOnButton:(UIButton *)button inAdView:(ATNativeADView *)adView {
    if (button == nil || adView == nil) { return; }

    // 幂等：重绑时先移除上一轮 Flame 手势（Flame 注册的事件只由 Flame 清理）
    [self fl_removeManagedCloseGesture];

    __weak typeof(self) weakSelf = self;
    UITapGestureRecognizer *flameCloseTap =
        [[UITapGestureRecognizer alloc] initWithTarget:weakSelf action:@selector(fl_handleManagedCloseTap:)];
    flameCloseTap.cancelsTouchesInView = YES;
    flameCloseTap.delegate = self;
    [button addGestureRecognizer:flameCloseTap];
    self.flameCloseGesture = flameCloseTap;

    // 竞争仲裁：第三方注册在关闭组件与 ATNativeADView 上的 tap 手势一律 require-fail
    // 指向 Flame 手势（官方公共仲裁 API；不移除第三方手势，仅 ✕ 区域让路）。
    // ✕ 区域之外的点击链路不受影响（requirement 只作用于双方都收到的同一条触摸）。
    NSMutableArray<UIGestureRecognizer *> *competitors = [NSMutableArray array];
    for (UIGestureRecognizer *g in button.gestureRecognizers) {
        if (g != flameCloseTap && [g isKindOfClass:[UITapGestureRecognizer class]]) {
            [competitors addObject:g];
        }
    }
    for (UIGestureRecognizer *g in adView.gestureRecognizers) {
        if ([g isKindOfClass:[UITapGestureRecognizer class]]) {
            [competitors addObject:g];
        }
    }
    for (UIGestureRecognizer *g in competitors) {
        [g requireGestureRecognizerToFail:flameCloseTap];
    }
    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeBinder][%@] managed close installed (competitors=%lu)",
                    self.renderId, (unsigned long)competitors.count]];
}

- (void)fl_handleManagedCloseTap:(UITapGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateEnded) { return; }
    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeBinder][%@] user close captured (source=FLAME_USER_CLOSE)", self.renderId]];
    if (self.userCloseHandler) { self.userCloseHandler(); }
}

- (void)fl_removeManagedCloseGesture {
    if (self.flameCloseGesture != nil) {
        [self.flameCloseGesture.view removeGestureRecognizer:self.flameCloseGesture];
        self.flameCloseGesture = nil;
    }
}

#pragma mark - Teardown（幂等）

- (void)teardown {
    if (_tornDown) { return; }
    _tornDown = YES;
    [self fl_removeManagedCloseGesture];
    [_pendingImageTokens removeAllObjects];
    _mountedMediaView = nil;
    [self.wrapperView removeFromSuperview];
    if (self.nativeADView != nil) {
        [self.nativeADView destroyNative];
    }
    self.nativeADView = nil;
    self.wrapperView = nil;
    [FlameLogger i:[NSString stringWithFormat:@"[AtNativeBinder][%@] teardown (wrapper removed, destroyNative once)", self.renderId]];
}

@end
