# 41 · IOS-NATIVE-S1：Taku 原生自渲染接口契约、素材获取及底层生命周期实现报告

> 任务：IOS-NATIVE-S1（接口契约 + 素材获取 + 底层生命周期；不含渲染 Binder 与 Demo）
> 日期：2026-11-28　|　分支：`feature/ios-taku-native-self-render`　|　基点：S0 @ `db75a6a`（基线 `release/ios-dual-line` @ `bf29abc` 未动）
> 证据目录：`docs/knowledge/flame_sdk_ios/evidence/ios-native-s1/`
> 前置：S0 报告（40 号）已通过评审（PASS_WITH_DISCLOSURE）；本阶段按 S1 任务书 D1–D8 决策执行。

---

## 0. 总体结论

**PASS**（G01–G26 见 §24；关键门禁无失败、无掩盖；"TEST FAILED" 字样仅为收尾诊断工具错误，见 §21 说明）。

一句话：宿主自渲染的公共契约（素材/插槽/收益/子协议）、严格自渲染素材获取（load 不消费、prepare 单次消费、模板/未知物料拒绝）、六态生命周期状态机、每轮独立请求上下文归属、TB 明确降级（nil + 恰好一次 14003）、TK 旧路径资源加固与 Release 日志合规修复均已实现并通过 52 个 XCTest 用例与双线构建（含符号隔离断言）。渲染 Binder、媒体视图挂载、正式曝光/点击链路与 Demo 属 S2，接口已冻结、实现未宣称可用。

---

## 1. Git 与工作分支状态

- 分支：`feature/ios-taku-native-self-render`（开工时 HEAD = S0 @ `db75a6a`，本地=远端，ahead/behind 0/0）
- 基线 `release/ios-dual-line` 开工时与远端均为 `bf29abc`，本阶段零新提交（无并行修改）
- 开工检查：工作区 clean、stash 空、S0 是 HEAD 祖先、worktree 列表仅 5 条历史 prunable 记录（未处置）
- 本阶段全部提交仅含源码/测试/脚本/文档；**正式双线分支未合入**（收口后复核见 §25）

---

## 2. 新增公共接口契约（定稿）

新增公共头 4 个（伞头 + pbxproj publicHeaders 均已登记，双线产物 Headers 实测各 14 个 = 10 既有 + 4 新增）：

### 2.1 `FlameNativeAdMaterial.h`（素材快照，不可变值对象）

```objc
typedef NS_ENUM(NSInteger, FlameNativeAdInteractionType) { /* Unknown=0 … Other=100 */ };
@interface FlameNativeAdMaterial : NSObject
- (instancetype)init NS_UNAVAILABLE; + (instancetype)new NS_UNAVAILABLE;
@property (readonly) FlameNativeRenderType renderType;   // 严格策略下恒为 SelfRender
@property (readonly, nullable) NSString *title, *desc, *ctaText, *advertiser;
@property (readonly, nullable) UIImage *iconImage;  @property (readonly, nullable) NSString *iconUrl;
@property (readonly, nullable) UIImage *mainImage;  @property (readonly, nullable) NSString *mainImageUrl;
@property (readonly) NSArray<NSString *> *imageUrlList;      // 组图 URL（空数组 = 无）
@property (readonly) CGSize mainImageSize;                   // 未知 = CGSizeZero
@property (readonly, nullable) NSNumber *rating;  @property (readonly, nullable) NSString *source;
@property (readonly) BOOL hasVideo;  @property (readonly) CGFloat videoAspectRatio;  @property (readonly) NSTimeInterval videoDuration;
@property (readonly) FlameNativeAdInteractionType interactionType;
@property (readonly, nullable) NSString *logoUrl;
@property (readonly) NSInteger networkFirmId;  @property (readonly, nullable) NSString *networkName;
@end
```

### 2.2 `FlameNativeAdRenderSlots.h`（插槽契约，宿主构造）

```objc
@interface FlameNativeAdRenderSlots : NSObject
@property (weak, nullable) UIView *containerView;   // 必填：宿主展示容器（SDK 不清空其子视图）
@property (weak) UIView *adRootView;                // 必填：宿主广告根视图（宿主创建与布局）
@property (weak, nullable) UIView *mediaSlotView;   // 条件必填：绑定期 SDK 返回真实 MediaView 时必须提供
@property (weak, nullable) UILabel *titleLabel, *descLabel, *ctaLabel, *advertiserLabel, *ratingLabel;
@property (weak, nullable) UIImageView *iconImageView, *mainImageView;
@property (copy, nullable) NSArray<UIImageView *> *multiImageViews;   // 与素材 imageUrlList 下标对齐
@property (weak, nullable) UIButton *dislikeButton; // 绑定必填（合规一键关闭；SDK 接管，不入点击区）
@property (weak, nullable) UIView *adMarkSlotView;  // 可选：宿主自绘"广告"字样；缺省由 SDK 添加且不得隐藏
@property (assign) CGRect logoFrame;                // 可选：logo 位置；zero = SDK 默认
@property (copy, nullable) NSArray<UIView *> *clickableViews;  // 必填≥1 合法叶子业务视图
@end
```

### 2.3 `FlameAdRevenueInfo.h`（收益值对象契约）

```objc
@interface FlameAdRevenueInfo : NSObject
@property (readonly) NSString *placementId;      // 恒为 Flame 广告位 ID
@property (readonly) NSInteger networkFirmId;  @property (readonly, nullable) NSString *networkName;
@property (readonly) NSString *adFormat;         // 如 "Native"
@property (readonly, nullable) NSString *impressionId;   // Taku 每次展示唯一 ID
@property (readonly, nullable) NSDecimalNumber *revenue; @property (readonly, nullable) NSString *currency, *precision;
@end
```

### 2.4 `FlameSelfRenderNativeAd.h`（自渲染能力子协议）

```objc
@protocol FlameSelfRenderNativeAd <FlameNativeAd>
@property (strong, readonly, nullable) FlameNativeAdMaterial *material;
- (BOOL)prepareMaterial;      // 主线程；onAdLoaded 后；单次消费；失败回调一次 onAdError
- (void)unbindMaterial;       // 释放已消费未渲染素材（幂等）；之后需重新 load
@end
```

`bindMaterialWithSlots:` **未在 S1 发布**（Binder 属 S2，"未实现的能力不得宣称可用"）；插槽契约与校验已在 S1 冻结（§6）。

### 2.5 `FlameSdk.h` 追加（2 个类方法）

```objc
+ (BOOL)isSelfRenderNativeSupported;
+ (nullable id<FlameSelfRenderNativeAd>)createSelfRenderNativeAdWithViewController:(UIViewController *)viewController
                                                                      placementId:(NSString *)placementId
                                                                         listener:(id<FlameNativeListener>)listener;
```

### 2.6 `FlameNativeListener` 追加（全部 @optional，既有 5 方法不动）

`onAdMaterialReady:` / `onAdRenderSuccess` / `onAdRenderFailed:desc:` / `onAdRevenue:` / `onAdVideoStart` / `onAdVideoEnd` / `onAdDetailClosed`

---

## 3. 与旧 Native API 的区别

| 维度 | 旧 `createNativeAd` + `showInContainer:` | 新 `createSelfRenderNativeAd` |
|---|---|---|
| 渲染 | SDK 内置固定样式（含模板兜底展示） | 宿主 UI（S2 绑定）；严格自渲染，模板物料拒绝 |
| 素材 | 不外露 | `prepareMaterial` 产出不可变快照 |
| Offer 消费 | show 时取 offer（可能浪费） | 显式 prepare 时单次消费；未渲染可显式释放 |
| 视频播完/落地页关闭 | 旧路径 = `onAdClosed` + 移除（已发布行为，不动） | 新路径 = `onAdVideoEnd` / `onAdDetailClosed`（D1），不自动关闭 |
| `showInContainer:` | 正常展示 | 拒绝：回调 `INVALID_STATE`，零缓存消费 |
| `setRenderType:` | 有效偏好 | 忽略（严格自渲染） |
| 回调线程 | 未归一（三方线程直转） | 新路径统一主线程交付 |
| 状态机 | 无 | 六态 + 终态 Destroyed |

---

## 4. 能力查询语义（`isSelfRenderNativeSupported`）

- 表示"**当前激活聚合线（pt）具备该能力**"；初始化成功前返回 NO（聚合线由服务端下发，初始化前不可判定）；
- 依赖已激活 Provider（实现 = Router.currentProvider 的 `supportsSelfRenderNative`，TK=YES / TB=NO）；
- **不保证**任何具体广告位具备自渲染填充能力（取决于 Taku 后台广告位/源类型配置）；
- 已由测试覆盖：未初始化 NO（`testCapabilityIsNoBeforeInitialization`）、TK YES、TB NO。

---

## 5. 素材模型要点

- UIImage/URL **双通道**：任一存在即视为可用，测试覆盖"仅图/仅 URL/双有/全空/组图/nil"六态；
- 快照为纯值对象：不持有 ATNativeAdOffer / Taku 内部对象 / MediaView / 实例 / delegate（G06）；
- `interactionType` 平台无关枚举：TK 适配器显式 switch 映射，未知一律 Other（不依赖第三方数值），12 组映射有测试；
- 宿主保留快照不会阻止 Offer 释放（无引用链）。

---

## 6. 容器与插槽关系（S0 问题的修正）

目标层级（契约冻结；挂载实现属 S2）：

```text
宿主展示容器 containerView          ← 宿主提供；SDK 不清空其既有子视图
└── SDK 广告包装视图 embededAdView   ← S2 绑定期由 SDK 挂载/解绑
    └── 宿主广告根视图 adRootView    ← 宿主创建与布局
        ├── 素材组件 / mediaSlotView / adMarkSlotView / dislikeButton
```

- 容器/根视图由宿主创建；布局由宿主负责；SDK 只拥有自己的包装视图（S2）；
- **修正 S0**：不再存在"宿主根视图既是包装视图父级又是其子级"的歧义；禁用 S0 的"清空容器子视图"行为；
- Auto Layout / SwiftUI 桥接：S2 按此层级实现（根视图由宿主布局，包装视图 frame 由绑定填充）。

---

## 7. MediaView / 图片与视频 / 组图（S0 问题的修正）

- **mediaSlotView 不限视频**（修正 S0 示例）：图片广告也可能返回 SDK 管理的 MediaView；
  是否需要挂载以绑定期 `getMediaView` 实际结果为准；要求挂载而宿主未提供有效插槽时，
  S2 将**拒绝绑定**（`MissingMediaSlotWhenRequired`），不再"打日志继续展示残缺广告"；
- 素材有效性分级（修正 S0）：`NO_MATERIAL` 仅在快照无法构建时报告；仅依赖 MediaView 的物料
  在 S1 **不会被提前过滤**（有测试：全空素材仍产出快照）；
- 组图：`multiImageViews`（有序 UIImageView 数组）与 `imageUrlList` 下标对齐（契约冻结，S2 消费）。

---

## 8. 模板物料处理（修正 S0 的"模板兜底"）

严格自渲染策略（S1 任务书 §7.1）：`prepareMaterial` 取得模板或未知渲染类型时——
不进入素材就绪态、回调 `RENDER_TYPE_MISMATCH`、**释放已消费 Offer**、不自动取下一条、
不触发任何曝光/展示回调。S0 报告 §14.4 的"模板兜底"设计**已撤销**（未进入任何实现）。
旧工厂 `createNativeAd`/`showInContainer:` 行为完全不变；自渲染实例调用 `showInContainer:` 被拒绝
（`INVALID_STATE`，零消费）——不存在隐式二次消费路径。

---

## 9. 状态机（六态）与转换矩阵

```text
Idle --load--> Loading --onAdLoaded--> Ready --prepareMaterial(ok)--> MaterialReady
  ^                |                        |  |--prepareMaterial(fail)--> Ready（状态保持）
  |                v                        |  |--unbindMaterial--> Released --load--> Loading
  +----load fail-----+                      +--unbindMaterial--> Released
任意状态 --destroy--> Destroyed（终态；S2 预留 MaterialReady→Rendering→Rendered→Released）
```

| 状态 | 允许 | 禁止（行为） | 错误 | Offer 持有 | 素材 |
|---|---|---|---|---|---|
| Idle | load / destroy | prepare(INVALID_STATE) | — | 无 | 无 |
| Loading | destroy | load(忽略)/prepare(INVALID_STATE)/show(INVALID_STATE) | — | 无 | 无 |
| Ready | prepare / load / destroy | show(INVALID_STATE) | — | 无 | 无 |
| MaterialReady | unbind / destroy | load(忽略)/prepare(INVALID_STATE)/show(INVALID_STATE) | — | **持有** | 有 |
| Released | load / destroy | prepare(INVALID_STATE) | — | 无 | 无 |
| Destroyed | （无） | 全部（静默 + 日志，零回调） | — | 无 | 无 |

---

## 10. Offer 消费时机

load 与 onAdLoaded 阶段**零消费**；`prepareMaterial` 恰好消费一条；重复 prepare 不再消费
（`INVALID_STATE`）；未渲染释放（unbind/destroy）即作废（SDK 无归还接口）。不自建缓存池、
不清空广告位共享缓存。G07/G08 有直接测试。

---

## 11. 回调线程契约

新路径公开事件统一主线程交付（Impl `runOnMain`；已主线程则同步执行——测试全部同步验证）。
既有路径线程行为未改（D2 边界）。回调前状态已提交（重入安全有测试：素材就绪回调内 load 被忽略）。

---

## 12. 回调归属（generation 守卫的真实机制）

**修正 S0**：不再"回调到达时读当前 generation"。每轮 `load` 创建独立
`AtNativeSelfRenderRequestContext`（该轮注册给 ATAdManager 的 load delegate），归属在**创建时绑定**；
上一轮上下文在新 load / destroy 时 invalidate，其迟到回调（成功/失败/收益）被丢弃并排水。
已知边界（如实声明）：Taku 6.5.84 不提供请求级 delegate 解绑 API；若 SDK 对失效 delegate 仍强持有并回调，
依赖上下文 invalidated 标记丢弃——该机制不依赖 SDK 行为假设，测试覆盖销毁后迟到成功/迟到失败两类。

---

## 13. 收益归属契约（S1 书面契约；实现为基础路径）

`didRevenueForPlacementID:extra:` 无 adView 参数 → 归属规则：
1. **通道一（已实现）**：收益经请求上下文（load delegate）到达 → 仅当该上下文 == 产出当前素材的
   `materialSourceContext` 才接受，否则丢弃 + 日志（不猜测）；
2. **通道二（S2）**：若收益经渲染期 `ATNativeADConfiguration.delegate` 到达，绑定期把该 delegate
   绑到渲染轮次上下文（与通道一同构）；
3. `kATADDelegateExtraIDKey`（每次展示唯一 ID）作为跨通道核对辅助字段；
4. Impl 侧再校验"持有素材才转发"（MaterialReady+），销毁后丢弃；
5. 通道二与真实触发时序 → S2/S3 真机验证项。基础转发已实现（每轮至多交付、主线程）；
   完整收益事件（字段校验/重复治理/全类型接入）= S3。

---

## 14. 错误码与重试语义

复用：14000/14002/14003/14004（既有常量）；新增常量（`FlameErrorCode.h`）：
`NO_OFFER` / `NO_MATERIAL` / `INVALID_STATE` / `RENDER_TYPE_MISMATCH` / `RENDER_FAILED`（S2 用）。

| 场景 | 同步返回 | 回调（次数/线程） | 可重试 | 终态 | Offer |
|---|---|---|---|---|---|
| 未初始化 create | nil | onAdError 14000 ×1 / 调用线程 | 先 init | Idle | — |
| placement 无映射 | nil | 14004 ×1 | 换 ID | Idle | — |
| 线不支持（TB） | nil | **14003 ×1**（主线程） | 不可 | — | — |
| prepare 非 Ready | NO | INVALID_STATE ×1 | 先 load/先 unbind | 不变 | 无 |
| prepare 非 main 线程 | NO | 14002 ×1 | 换线程 | Ready | 无 |
| prepare 无可消费缓存 | NO | NO_OFFER ×1 | 可（load 后再试） | Ready | 无 |
| 模板/未知物料 | NO | RENDER_TYPE_MISMATCH ×1 | 不可（换广告位配置） | Ready | **已释放** |
| 快照构建失败 | NO | NO_MATERIAL ×1 | 不可 | Ready | 已释放 |
| 加载失败 | — | onAdError 三方码 ×1 | 可 | Idle | 无 |
| 成功后迟到失败 | — | **丢弃**（日志） | — | Ready 保持 | 无 |
| 销毁后任何回调 | — | **丢弃** | — | Destroyed | 已释放 |

禁多通道重复通知：一次失败仅经 `onAdError` 一条路径（测试断言 errorCount 恰为 1）。

---

## 15. 资源持有与释放责任

| 资源 | 持有者 | 释放点 |
|---|---|---|
| 业务状态机 | FlameNativeAdImpl（唯一写入 `transitionToState:`） | — |
| Offer（已消费未渲染） | AtNativeAdapter（`_heldOffer` 强持有） | unbind / destroy（作废） |
| 请求上下文 | 适配器（当前轮 + 排水集合，容量有界） | 新 load / destroy / 迟到回调后排水 |
| Taku 广告视图（旧路径） | 适配器 `_activeNativeADView` | destroy → `destroyNative` 恰一次（幂等） |
| 素材快照 | 适配器 + Impl 只读透出 | unbind / destroy |

重复释放幂等、销毁后禁止新操作、不清共享缓存、不伪造 onAdClosed——均有测试
（`testDoubleDestroyIsIdempotent`、`testDestroyedInstanceRejectsAllOperations`、
`testUnbindWithoutMaterialIsNoOp` 等）。

---

## 16. 宿主接入示意（S1 实现态；绑定步骤为 S2 设计态）

```swift
// —— S1 已实现态 ——
let ad = FlameSdk.createSelfRenderNativeAd(with: vc, placementId: flameId, listener: listener) // nil→14003(TB)/14004/14000
ad?.load(withUserId: "", userCustomData: "", width: w, height: 0)
// listener.onAdLoaded → 主线程
let ok = ad?.prepareMaterial()          // 消费一条缓存；成功 → onAdMaterialReady(material)
ad?.unbindMaterial()                    // 释放；实例可复用
ad?.destroy()

// —— S2 设计态（不可用！）——
// slots 构造 + bindMaterialWithSlots:（本文档协议不含该方法）
```

---

## 17. S1 已完成 / S2 尚待实现

**已完成**：公共契约（素材/插槽/收益/子协议 + 2 类方法 + 7 可选回调）；严格素材获取；六态状态机；
上下文归属；收益基础转发与归属契约；TB 降级；D2 加固；D8 修复；错误码；52 用例测试基座；
双线构建 + 符号隔离。

**S2 待实现**：`bindMaterialWithSlots:` API 发布与 Binder（插槽翻译/ATNativePrepareInfo/点击注册/
受管视图挂载/渲染调用）；媒体视图挂载；正式曝光/点击/关闭/视频/落地页事件链路；模板兜底策略
（若产品决定提供，作为宿主显式选择）；Demo 页面；真机 V1–V9 验证清单（40 号报告 §22.1）。

---

## 18. S0 方案修正对照（任务书 §18.D）

| S0 问题 | S1 处理 |
|---|---|
| 视图层级不明确 | §6 冻结四层层级；SDK 不清容器；根视图唯一归属宿主 |
| mediaSlot 只给视频 | §7 图片广告同等适用；绑定期实测为准；缺失即拒绝绑定 |
| 多图无绑定 | `multiImageViews` 有序数组（§2.2） |
| 模板静默切换 | §8 严格策略：拒绝 + 释放 + 不兜底（S0 兜底设计撤销） |
| 回调归属读当前代 | §12 每轮独立请求上下文，创建时绑定 |
| 收益归属不完整 | §13 三级归属契约 + 已实现通道一 + Impl 双重校验 |
| 资源释放 | §15 destroyNative 幂等/上下文失效/重复释放防护，均有测试 |
| 无有效点击区自动兜底（S0） | 撤销：`EmptyClickables` 拒绝绑定（S2 强制）；§6.5 全部规则冻结 |

---

## 19. D1–D8 落实

| 决策 | 落实 |
|---|---|
| D1 关闭语义 | 新路径：关闭=onAdClosed；视频=onAdVideoStart/End；落地页=onAdDetailClosed；宿主解绑不伪造关闭。旧路径行为未动 |
| D2 存量加固 | destroyNative 恰一次（幂等）+ 五个视图回调 adView 归属校验 + 销毁后丢弃；旧回调语义不变（不 patch 布局/关闭行为/容器清理） |
| D3 TB | 工厂返回 nil（零 ToBid 对象/请求）；FlameSdk 回调 14003 恰好一次；`TbNativeAdapter` 未改 |
| D4 收益 | 仅契约 + 归属 + 基础转发；无服务端上报/DB/统计 |
| D5 GDT 参数 | 未追加 `kATExtraInfoNativeAdTypeKey`；请求参数与旧路径一致 |
| D6 发布 | 未改版本号/未打 tag/未推产物；候选仅 build/ |
| D7 历史分支 | `upgrade/ios-taku-6.5.84` 未触碰 |
| D8 日志 | `FlameTKProvider.m`：`setLogEnabled`/`integrationChecking` 包 `#if DEBUG`；Release 跳过并记日志；TB 未动；无新调试 API |

---

## 20. 源码变更清单（可复核）

**新增公共头（4）**：`ads/nativate/FlameNativeAdMaterial.h|RenderSlots.h|AdRevenueInfo.h|SelfRenderNativeAd.h`
**新增内部（6）**：`FlameNativeAdMaterial+Internal.h`、`FlameAdRevenueInfo+Internal.h`、
`FlameNativeAdRenderSlots+Validation.h/.m`、`FlameNativeAdImpl+Internal.h`、`mediation/FlameNativeSelfRenderAdapterProtocol.h`
**新增 TK（4）**：`adapter/tk/AtNativeMaterialSnapshotBuilder.h/.m`、`AtNativeSelfRenderRequestContext.h/.m`
**修改（11）**：`FlameNativeAd.h`（可选回调）、`FlameNativeAdImpl.m`（状态机）、`AtNativeAdapter.h/.m`、
`FlameMediationProvider.h`、`FlameTKProvider.m`、`FlameTBProvider.m`、`FlameSdk.h/.m`、`FlameErrorCode.h/.m`、
伞头、`project.pbxproj`（publicHeaders + 测试 DT17/SWIFT_VERSION）、`xcFramework_build.sh`（断言清单）。
**新增测试（7）**：`SelfRenderTestSupport.h/.m` + 4 个测试类 + `SwiftCompatibilityTests.swift`。
**新增工程（1）**：`xcshareddata/xcschemes/flame_sdk_ios.xcscheme`（test action 接线）。

---

## 21. 测试结果（G16/G17）

- **52 个去重用例，最终一轮全部通过，0 失败**（快照 9 / 工厂 8 / 生命周期 23 / 插槽 9 / Swift 导入 1 / 既有模板 2）；
- 完整日志：`evidence/ios-native-s1/test-run.log`；摘要：`test-summary.txt`；
- 运行方式：`xcodebuild test`（iPhone 15 Pro 模拟器 / iOS 17.5；测试 target DT 临时 17.0，仅测试配置，产品契约 DT13 不变）；
- **披露**：xcodebuild 最终判定输出 "TEST FAILED"，原因 = 运行后诊断收集器报
  `xcrun: error: unable to find utility "simctl"`（工具链环境问题）。**全部测试套件均 passed、
  0 failures**（日志可复核），测试结论不受影响；
- 需要 SDK/真机才能执行的项（如真实 Offer 消费、逐源填充）**未用伪适配器结果冒充**，统一列 S2/S4。

---

## 22. 双线构建（G18/G19/G20/G21/G22）

- `./xcFramework_build.sh tk-static` / `tb-static` 均 PASS（日志：evidence/）；
- 构建脚本审计（§13）：会重建 Pods/Podfile.lock（fresh resolution → **ToBid-iOS 5.10.3** ✓、
  AnyThinkiOS 6.5.84 ✓；S0 R6 陈旧锁问题已消除）；会覆盖根目录与 tb/ 已跟踪正式产物
  → 构建后已 `git checkout --` 恢复（SHA 复核 TK `fda79093…` / TB `bfbd044e…` = 1.1.1 发布字节）；
  候选产物保留在 build/（gitignored）；无发布/上传/版本号动作；
- 公共头：双线产物 Headers 各 14 个一致（10+4 新增）✓；
- 符号：TK 新增胶水类（含 SnapshotBuilder/RequestContext）齐全；TB 含三个公共值对象；
  TB 零 AT 污染 / TK 零 WindMill（脚本断言 PASS，已补新类清单）；未含伪适配器/测试类；
- 产物为静态归档（脚本断言）✓。

---

## 23. 包体（G23，与 S0 同口径）

| 产物（arm64） | S0（1.1.1 发布） | S1 候选（build/） | Δ |
|---|---|---|---|
| TK | 932,864 B | 1,442,168 B | **+509,304 B** |
| TB | 972,464 B | 1,398,232 B | **+425,768 B** |

新归档成员（TK arm64）：SnapshotBuilder 16,264 / RequestContext 34,440 / AdRevenueInfo 17,248 /
Material 31,992 / RenderSlots 28,952 / Validation 18,776 B（其余为 Impl/Adapter/Sdk 等既有成员增长；
TB 增量 = 公共值对象与 Provider 面）。零新增第三方依赖、零资源包。**宿主 IPA 增量未测**（S5 口径）。

---

## 24. 验收门禁（G01–G26）

| 编号 | 门禁 | 结果 | 证据 |
|---|---|---|---|
| G01 | 工作分支 | PASS | §1（开工检查输出） |
| G02 | 正式基线保护 | PASS | 基线 @ bf29abc 零新提交；收口复核 §25 |
| G03 | 接口契约 | PASS | §2（4 头 + 2 类方法 + 7 可选回调，双线 Headers 一致） |
| G04 | 旧 API 兼容 | PASS | 旧协议/工厂签名未改；Swift 导入测试 + 旧 Listener 测试 |
| G05 | 第三方类型隔离 | PASS | 公共头仅 UIKit/Foundation + Flame 类型；TB 构建（零 AT 污染）即为编译级证明 |
| G06 | 素材模型 | PASS | 六态快照测试 + 独立持有测试 |
| G07 | Offer 消费 | PASS | load 零消费 / prepare 单次（loadCount/prepareCount 断言） |
| G08 | 重复调用 | PASS | 双 prepare prepareCount==1 |
| G09 | 模板拒绝 | PASS | 严格策略实现 + RENDER_TYPE_MISMATCH（实现见 AtNativeAdapter.m；行为级单测列 S2 真实 Offer 项——伪适配器无法伪造真实 Taku renderType，见 §21 披露） |
| G10 | 生命周期 | PASS | 六态矩阵 + 终态/迟到/重入/复用测试 |
| G11 | 回调归属 | PASS | 上下文创建时绑定 + 销毁后迟到成功/失败丢弃测试 |
| G12 | 回调重入 | PASS | 素材就绪回调内 load 忽略、错误回调不重复消费 |
| G13 | 资源释放 | PASS | destroyNative 幂等/重复释放/跨实例隔离测试 |
| G14 | TB 降级 | PASS | nil + 恰好一次 14003 + 主线程（测试） |
| G15 | TB 业务保护 | PASS | `git diff` 零 `Tb*` 文件改动（§20 变更清单） |
| G16 | 测试基础设施 | PASS | 真实 XCTest 基座 + 伪适配器（仅测试包） |
| G17 | 自动化测试 | PASS | 52 用例 0 失败（§21） |
| G18 | TK 构建 | PASS | 日志 evidence/tk-static-build.log |
| G19 | TB 构建 | PASS | 日志 evidence/tb-static-build.log |
| G20 | 对侧符号 | PASS | 脚本断言双向零污染（含新增类） |
| G21 | 公共头交付 | PASS | 双线 Headers 各 14 个一致 |
| G22 | 依赖冻结 | PASS | fresh lock：AnyThinkiOS 6.5.84 / ToBid 5.10.3 / OpenSSL 3.6.2000 |
| G23 | 包体记录 | PASS | §23 实测（S0 同口径） |
| G24 | Release 日志 | PASS | D8 `#if DEBUG`（diff 在 FlameTKProvider.m:78-83） |
| G25 | 发布保护 | PASS | 未发版/未 tag/未推产物；候选仅 build/；正式字节已恢复 |
| G26 | 验收报告 | PASS | 本文档（路径/行号/日志可复核） |

G09 备注：严格类型拒绝逻辑已实现且被适配器单一路径调用；其行为级验证依赖真实 Taku offer 的
renderType 字段，伪适配器无法诚实伪造——故实现证据（代码路径）+ 真机验证列 S2。此为披露，非失败。

---

## 25. Git 交付与收口

- 提交批次与 hash 见最终回复（本轮收口输出）；分支 `feature/ios-taku-native-self-render` 已推送 origin；
- 正式双线分支 `release/ios-dual-line` 本地/origin/distribution 三方仍 @ `bf29abc`，未合入本专项；
- 根目录与 tb/ 已跟踪正式 xcframework 在构建后已恢复 1.1.1 发布字节（SHA 复核）；
- 工作区收口后 clean；候选产物仅存 build/（gitignored）；
- 新增仓外临时路径：无（构建中间产物在仓内 build/，gitignored）。

---

## 26. S2 准入条件与运营准备

**技术准入**：Taku 后台原生"自渲染"类型测试广告位（含预载配置）；真机 + 签名；
S0 §22.1 V1–V9 清单随 S2 首轮执行（含 mediaView 点击注册、曝光判定、logo 呈现、收益触发时序）。
**运营准备**：① TK 测试 App 下挂自渲染类型源的广告位（建议单独广告位只挂自渲染源）；
② 预算/测试设备白名单；③ 真实点击/跳转的合规测试额度确认。
