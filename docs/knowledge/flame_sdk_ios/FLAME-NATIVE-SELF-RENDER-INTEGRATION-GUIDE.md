# Flame iOS SDK 原生自渲染 · 客户正式接入手册

> 文档状态：**RELEASED**（Flame iOS SDK 1.2.0 · 2026-11-29 正式发布）
> 适用：Flame iOS SDK **1.2.0 正式通用版本**（TK 线 = Taku/TopOn 6.5.84；TB 线公共 API 一致但自渲染返回 14003）
> 公开接口：`FlameSdk` / `FlameSelfRenderNativeAd` / `FlameNativeAdRenderSlots` / `FlameNativeAdMaterial` / `FlameNativeListener`
> 客户**无需 import AnyThink，无需调用任何 Taku 接口**——全部平台兼容由 Flame SDK 承担。

## 1. 线路与能力判断

Flame SDK 分 TK 线（聚合 Taku/TopOn）与 TB 线（聚合 ToBid）。宿主自渲染为 **TK 线专属能力**：

```objc
BOOL supported = [FlameSdk isSelfRenderNativeSupported]; // TK=YES；TB=NO
```

TB 线调用自渲染工厂会同步回调 `onAdError(14003)` + 返回 nil（恰好一次）。请宿主以能力判断分流：TB 线请使用既有模板 Native（`FlameNativeAd`，接口不变）。

## 2. 初始化与接入流程

**第一步 初始化**：按 Flame SDK 主文档完成初始化（appId/appKey + 广告位映射）。
**第二步 能力判断**：`isSelfRenderNativeSupported`。
**第三步 实例化**：`createSelfRenderNativeAdWithViewController:placementId:listener:`。
**第四步 加载**：实例 `load`（不消费缓存）→ `onAdLoaded`。
**第五步 素材准备**：`prepareMaterial`（原子消费恰好一条 Offer）→ `onAdMaterialReady`。
**第六步 构建插槽并绑定**：构造 `FlameNativeAdRenderSlots`，调 `bindMaterialWithSlots:`。
**第七步 事件驱动**：以 12 个公开事件驱动 UI 状态（见 §7）。
**第八步 释放**：页面退出 `destroy`；用户关闭由 SDK 契约交付 `onAdClosed`（见 §9）。

完整流程时序：

```
create → load → onAdLoaded → prepareMaterial → onAdMaterialReady
       → bindMaterialWithSlots: → onAdRenderSuccess → onAdShow（正式曝光）
       → [onAdRevenue / onAdClicked / onAdVideoStart/End / onAdDetailClosed]
       → onAdClosed（用户关闭，恰一次）→ 移除卡片 → destroy（页面退出）
```

## 3. 公开 API 签名

### 3.1 能力判断

```objc
+ (BOOL)isSelfRenderNativeSupported;   // TK=YES；TB=NO
```

### 3.2 工厂方法（FlameSdk）

```objc
+ (nullable id<FlameSelfRenderNativeAd>)createSelfRenderNativeAdWithViewController:(UIViewController *)viewController
                                                                      placementId:(NSString *)placementId
                                                                         listener:(id<FlameNativeListener>)listener;
```

- 未初始化：同步回调 `onAdError(14000)` + 返回 nil
- 广告位无映射：同步回调 `onAdError(14004)` + 返回 nil
- 当前线不支持（TB）：同步回调 `onAdError(14003)` + 返回 nil（恰好一次）

### 3.3 实例方法（FlameSelfRenderNativeAd，继承 FlameNativeAd）

| 方法 | 契约 |
|---|---|
| `load` | 发起加载，不消费缓存 |
| `isReady` / `isLoading` | 状态查询 |
| `prepareMaterial` | 原子消费一条 Offer → 素材快照；成功 YES + `onAdMaterialReady`；重复调用 NO + `INVALID_STATE` 不重复消费 |
| `bindMaterialWithSlots:` | 绑定宿主插槽并提交正式渲染（详见 §5/§6） |
| `unbindMaterial` | 释放"已消费未渲染/已渲染"素材；幂等；**不产生 onAdClosed**；调用后实例回可 load 复用状态 |
| `remove` / `destroy` | 释放/销毁；destroy 为终态 |
| `material`（属性） | 当前素材快照；prepareMaterial 成功且未释放时非空 |

状态机：`Idle →load→ Loading →onAdLoaded→ Ready →prepareMaterial→ MaterialReady →unbind→ Released →load→ ...`；任意状态 `destroy → Destroyed`（终态）。

## 4. 素材字段（FlameNativeAdMaterial）

| 字段 | 类型 | 说明 |
|---|---|---|
| `renderType` | enum | 渲染类型；自渲染实例**严格拒绝模板/未知物料**（RENDER_TYPE_MISMATCH 并释放 Offer） |
| `title` / `desc` / `ctaText` / `advertiser` | NSString* | 文案素材，均可空 |
| `iconImage` / `iconUrl` | UIImage*/NSString* | 图标（图片与 URL 至少形态之一） |
| `mainImage` / `mainImageUrl` | UIImage*/NSString* | 主图 |
| `imageUrlList` | NSArray<NSString*>* | 组图 URL 有序数组 |
| `mainImageSize` | CGSize | 主图原始尺寸 |
| `rating` | NSNumber* | 评分 |
| `source` | NSString* | 来源 |
| `hasVideo` | BOOL | 是否含视频 |
| `videoAspectRatio` | CGFloat | 视频宽高比 |
| `videoDuration` | NSTimeInterval | 视频时长 |
| `interactionType` | enum | 交互类型 |
| `logoUrl` | NSString* | 平台 Logo URL |
| `networkFirmId` / `networkName` | NSInteger/NSString* | 网络 ID/名称（诊断用） |

素材字段均可能为空（网络侧不保证齐全）；宿主 UI 必须容忍缺省。

## 5. RenderSlots 全属性、必填条件与布局要求

目标层级（契约）：

```
containerView（宿主展示容器）
└── SDK 广告包装视图（绑定期由 SDK 挂载）
    └── adRootView（宿主根视图：宿主创建、宿主布局）
        ├── 素材组件（标题/描述/CTA/图标/主图/组图/评分/广告主）
        ├── mediaSlotView（媒体插槽）
        ├── adMarkSlotView（宿主自绘"广告"字样时提供）
        └── dislikeButton（合规必填，SDK 接管点击）
```

| 属性 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `containerView` | UIView* weak | **必填** | SDK 广告包装视图挂载点；SDK 不清空其既有子视图 |
| `adRootView` | UIView* weak | **必填** | 宿主根视图 = 素材填充与点击注册边界 |
| `mediaSlotView` | UIView* weak | 条件必填 | 当绑定期 SDK 返回真实 MediaView 时必须提供（**图片广告同样可能返回，不限视频**） |
| `titleLabel/descLabel/ctaLabel/advertiserLabel/ratingLabel` | UILabel* weak | 可选 | 传入则 SDK 填充并参与渲染；Taku 仅支持 UILabel 绑定 |
| `iconImageView/mainImageView` | UIImageView* weak | 可选 | SDK 填充 |
| `multiImageViews` | NSArray<UIImageView*>* copy | 可选 | 组图视图，按宿主提供顺序与 imageUrlList 下标对齐；SDK 逐位填充实际获取到的图片，未获取到图片的视图保持占位（清空状态）；视图数量由宿主按卡片布局决定，无需与素材数量相等 |
| `dislikeButton` | UIButton* weak | **必填（合规）** | SDK 接管点击回调 onAdClosed；**不得加入 clickableViews** |
| `adMarkSlotView` | UIView* weak | 可选 | 宿主自绘广告字样；缺省时 SDK 绑定期加默认角标（不得隐藏） |
| `logoFrame` | CGRect | 可选 | 平台 Logo 位置；CGRectZero=默认右下角 50×50；Logo 不可隐藏 |
| `clickableViews` | NSArray<UIView*>* copy | **必填 ≥1** | 仅叶子业务视图；不得含 containerView/adRootView/mediaSlotView/dislikeButton/素材组件以外的父视图；空或含非法视图=绑定被拒 |

绑定返回值语义：

- **YES** = 绑定与渲染提交成功（包装视图已挂载）——**≠曝光**；曝光仅以 `onAdShow` 为准
- **NO** = 本次失败。A 类（参数/层级，未创建第三方资源）修正后可重绑不重复消费；B 类（渲染资源已创建后失败）释放素材与 Offer，实例回 Released 需重新 load
- 异步媒体/图片加载异常不翻转返回值（加载失败保持占位，不影响已提交渲染与点击）
- 失败原因经 `onAdRenderFailed:desc:`（每次失败恰一次）

## 6. 图片、组图与视频 MediaView 使用规则

1. **mediaSlotView 不限于视频**：部分平台图片广告同样返回 SDK 管理的 MediaView，是否需要挂载**以绑定期实际结果为准**——宿主应始终提供 mediaSlotView（按卡片布局给足固定或自适应区域）。
2. 视频创意：`material.hasVideo=YES` 时媒体区按 `videoAspectRatio` 预留高度；SDK 管理播放与事件。
3. 组图：`imageUrlList` + `multiImageViews` 下标对齐填充；条目缺失（nil 或 URL 空）时该位不渲染，宿主布局需容忍。
4. 主图/图标：SDK 按素材填充 `mainImageView`/`iconImageView`；素材缺省时占位。
5. 平台 Logo：SDK 自行添加（不可隐藏），`logoFrame` 仅调位置。
6. 媒体内容缺失（白屏）根因待厂商确认。媒体内容异常时，宿主应保留必要的诊断信息并通过正常技术支持渠道反馈；**未经平台确认，不得隐藏、替换或调整平台必需的 MediaView，不得修改真实曝光事件**；也无需遍历任何第三方 SDK 内部视图树。

## 7. 12 个公开事件完整契约（本节自足，无需引用内部报告）

`FlameNativeListener`（新增回调均为 @optional；主线程回调）：

| # | 事件 | 触发时机 | 契约要点 |
|---|---|---|---|
| 1 | `onAdLoaded` | load 成功 | 实例可 prepareMaterial |
| 2 | `onAdError:desc:` | 加载/参数/状态错误 | 附 14xxx/INVALID_STATE 等错误码 |
| 3 | `onAdShow` | 正式曝光 | **唯一曝光依据**（bindMaterial 返回 YES ≠ 曝光） |
| 4 | `onAdClicked` | 正式点击 | 用户点击 clickableViews |
| 5 | `onAdClosed` | **用户关闭，恰好一次** | 见 §9 统一关闭契约 |
| 6 | `onAdMaterialReady:` | prepareMaterial 成功 | 附素材快照 |
| 7 | `onAdRenderSuccess` | 渲染提交成功 | bindMaterial YES 的对应回调 |
| 8 | `onAdRenderFailed:desc:` | 渲染失败 | 每次失败恰一次 |
| 9 | `onAdRevenue:` | 收益回调 | NSDecimalNumber 原值（§10） |
| 10 | `onAdVideoStart` | 视频开始 | 部分网络可能不上报（§13） |
| 11 | `onAdVideoEnd` | 视频结束 | 同上 |
| 12 | `onAdDetailClosed` | 广告详情页关闭 | 非 onAdClosed |

## 8. 错误码及有限重试策略

| 错误码 | 含义 | 处置建议 |
|---|---|---|
| `14000` | 未初始化 | 先初始化再创建实例 |
| `14001` | appId 非法 | 检查初始化参数 |
| `14002` | 参数非法 | 检查 placementId 等入参 |
| `14003` | 平台不支持（TB 线自渲染） | 分流模板 Native；不重试自渲染 |
| `14004` | 广告位无映射 | 检查平台配置映射 |
| `14005` | init 拒绝（appId/appKey 为空） | 检查初始化配置 |
| `INVALID_STATE` | 状态机非法操作（如重复 prepareMaterial） | 检查调用时序，不重试 |
| `RENDER_TYPE_MISMATCH` | 模板/未知物料被严格拒绝 | 正常语义（严格自渲染），按无素材处理 |
| `NO_OFFER` | 广告位缓存不足（并发/错峰冲突） | **真实失败**：可稍后有限重试（建议指数退避，如 30s/2min/5min，单实例 ≤3 次）；勿无限轮询 |

## 9. SDK 统一关闭

**统一关闭契约（冻结）**：宿主只注册 `slots.dislikeButton`，其余全部由 SDK 承担：

1. 用户点击关闭组件 → SDK 完成平台兼容、手势仲裁、资源释放、去重；
2. 客户收到 `onAdClosed` **恰好一次**；
3. 客户仅做 UI 动作：移除卡片 / 折叠占位；**无需**调 unbindMaterial/destroy 实现用户关闭；
4. **不触发 onAdClosed 的场景**：unbindMaterial（宿主业务解绑）/ destroy / 页面退出 / 视频结束 / onAdDetailClosed / 加载或渲染失败；
5. 关闭是**单卡隔离**的：关闭一张卡不影响其他实例。

客户**不需要**按素材类型/平台/手势写任何关闭兼容逻辑（历史"大变小"问题的平台差异已由 SDK 统一承担）。

## 10. 收益字段、精度及事件时序

```objc
// FlameAdRevenueInfo
placementId / networkFirmId / networkName / adFormat / impressionId
revenue (NSDecimalNumber) / currency / precision
```

- `revenue` 为平台原值 NSDecimalNumber（保持精度）；**NaN/Infinity/负值按缺失处理 = nil**；**缺失 ≠ 零收益**；
- `currency`/`precision` 平台原值传递；
- `impressionId` 展示级去重（同一展示的收益只交付一次）；
- **时序**：收益可能**先于** `onAdShow` 到达；合法窗口 = MaterialReady/Rendering/Rendered；关闭后迟到收益由状态机窗口守卫拦截（计费口径见 VENDOR-07，厂商确认中）；
- 多实例归属：收益按实例交付，互不串扰。

## 11. 页面级生命周期及信息流管理

1. **强持有实例**（弱引用会立刻释放导致无回调）；
2. **信息流/多卡页面**：建议页面级会话管理（进入页面创建会话并错峰加载，退出页面统一 destroy）。本 SDK **不强制**客户采用某种会话管理结构，只要求：页面退出必须 destroy 全部实例；同一 placement 多实例**建议错峰加载**（如 2s 间隔），避免 `NO_OFFER`；
3. 同一 placement 的"并请求数"由宿主在广告平台配置，**无需**与实例数强制相等；错峰加载与 NO_OFFER 有限重试为**可选建议**，不构成对填充结果的承诺；
4. 退出页面后旧实例回调会被 SDK 隔离，不会串扰新页面实例；
5. Swift/SwiftUI 宿主参考 §12 Swift 示例的页面级会话管理器模式。

## 11.5 平台受管组件差异

**平台受管组件**：酷盈摇动提示、KS 奖励弹窗为网络受管组件，横版紧凑布局需预留动态空间（PARTIAL）。

## 12. 完整示例

完整可编译示例随交付：

- ObjC 与 Swift 示例已随 **1.2.0 正式候选**在最小客户工程中经真实 CocoaPods 依赖解析（vendored XCFramework + AnyThinkiOS 6.5.84 依赖闭包）完整编译+链接验证（BUILD SUCCEEDED，链接产物含两示例全部符号）

核心片段（ObjC）：

```objc
// 1) 工厂
id<FlameSelfRenderNativeAd> ad = [FlameSdk createSelfRenderNativeAdWithViewController:self.vc
                                                                          placementId:@"你的Flame广告位ID"
                                                                             listener:self];
// 2) 加载→素材→绑定
[ad load];
// onAdLoaded →
BOOL ok = [ad prepareMaterial];   // onAdMaterialReady →
FlameNativeAdRenderSlots *s = [[FlameNativeAdRenderSlots alloc] init];
s.containerView = container;      // 必填
s.adRootView = cardRoot;          // 必填
s.mediaSlotView = mediaArea;      // 建议（图片广告同样可能需要）
s.dislikeButton = closeButton;    // 合规必填
s.clickableViews = @[btn1, btn2]; // ≥1 叶子视图
BOOL bound = [ad bindMaterialWithSlots:s]; // YES≠曝光，等 onAdShow
```

## 13. 广告源支持范围及已知限制（S4 冻结口径）

**已真机验证**：Taku ADX、快手 KS（多轮真机：加载/曝光/点击/关闭/收益全链路）。

**未逐源验证（NOT_RUN_DEFERRED，共 11 源）**：优量汇 GDT、百度、穿山甲 CSJ、GroMore、美数、ZY、Funlink、倍孜、Sigmob、AdGain、FSUnion。注意：**依赖存在不表明该版本明确支持原生自渲染**（官方能力未核验）；AdGain/FSUnion 为独立集成路径。按实际投放/客户反馈开展针对性验证。

**已知限制**：
- KS 视频开始/结束事件未回调（CALLBACK_NOT_RECEIVED）；
- KS 奖励弹窗、酷盈摇动提示横版布局为 PARTIAL；
- 媒体内容缺失（白屏）根因待厂商确认（VENDOR-03）；
- 关闭后迟到收益计费口径待厂商确认（VENDOR-07）。

以上即客户公开口径兼容性说明（自足于本节）；内部详细矩阵另存于 SDK 内部验收资料，不在客户交付包内。

---

*Flame iOS SDK 团队 · 2026-11-29 · RELEASED（v1.2.0，正式通用版本）*
