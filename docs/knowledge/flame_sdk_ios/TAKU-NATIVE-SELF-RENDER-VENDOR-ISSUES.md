# Taku 原生自渲染厂商技术问题单（Flame iOS SDK）

> 提交方：Flame iOS SDK 团队（负责人审核后对外提交）
> 涉及版本：AnyThinkiOS 6.5.84（CocoaPods AnyThinkiOS/core）；_adapter：AnyThink 自渲染官方路径
> 测试环境：iPhone 16 Pro（iOS 18.x），Xcode 26.0.1 工具链，iOS 18 SDK
> 测试广告位：q34584612782（Taku 测试位，app=SDK_test b64032443515）
> 宿主：Flame iOS SDK 宿主自渲染（ATNativeADView + ATNativePrepareInfo + rendererWithConfiguration，官方 Demo 同款接法）

本文件汇总 Flame 侧已取证、待 Taku 确认的六类问题。所有现象均有真机日志/视图树证据（可随工单附上）。

## S4 处置表（2026-11-29，负责人已决策取消逐源真机强制门禁，本表为备案口径）

| 单号 | 主题 | S4 处置 | 发布风险归属 |
|---|---|---|---|
| VENDOR-01 | dislikeButton 被分类为广告点击（P0） | SDK 侧仲裁修复兜底（真机 100% 关闭/0 误点击；UIKit 公共手势 API 不等于 Taku 已认可当前仲裁方案），保持提交厂商确认 | 跟踪项（有兜底） |
| VENDOR-02 | 手势仲裁对 dislike 统计/负反馈影响（P1） | 保持提交厂商确认 | **列入发布风险清单**（关闭仲裁统计影响） |
| VENDOR-03 | MediaView 挂载正确但素材不显示（P0，媒体观察过媒体内容缺失（根因待确认）） | 未收口，保持提交厂商确认 | **列入发布风险清单**（媒体白屏+曝光准确性） |
| VENDOR-04 | 视频开始/结束回调未收到（P1） | CALLBACK_NOT_RECEIVED 口径冻结（不描述为全部自渲染路径不可达），保持提交厂商确认 | 列入（事件完整性） |
| VENDOR-05 | 酷盈摇条 / KS 奖励组件布局生命周期规范（P1） | PARTIAL 口径冻结 | 列入（PARTIAL 披露） |
| VENDOR-06 | dislikeButton 手势跨 bind 重复注册及清理规范（P2） | SDK 侧 100 轮幂等测试证明 Flame 自有手势零残留（**不替代第三方资源释放验证**），保持提交厂商确认 | 跟踪项 |
| VENDOR-07 | 用户关闭后迟到收益计费与归属（P2，S5 新增） | SDK 状态机窗口守卫兜底，保持提交厂商确认 | 跟踪项（计费口径待厂商） |

> 处置原则：VENDOR-02/03/04 明确列入正式发布风险清单，不得因取消逐源测试而删除或标记已解决；VENDOR-01/06 有 SDK 侧兜底+测试覆盖，作跟踪项；VENDOR-05 为 PARTIAL 披露。

---

## VENDOR-01 自渲染 dislikeButton 点按被分类为广告点击（P0）

**现象**：宿主按官方契约注册 dislikeButton（prepareInfo.dislikeButton，未加入 clickableViews）。点按 ✕ 时
ATNativeADView 整卡 tap 手势与网络层（酷盈 SDM/KS 瀑布）全卡片可点规则把该点按分类为广告点击：
触发 onAdClicked + 跳转，宿主按钮TouchUpInside 被手势仲裁取消，关闭失效。

**复现**：媒体类创意（酷盈 SDM/KS 瀑布：视频/组图类）在自渲染布局上，点 prepareInfo 注册的 dislikeButton。

**官方契约核对**：已按官方文档与官方 Demo（FeedSelfRenderVC.m）逐项对齐（prepareInfo.mediaView 绑定、
组件顺序、clickableViews 内容）。官方明确"关闭按钮无需注册点击事件；父视图整体注册会导致点击关闭按钮
还触发点击事件"——宿主已遵守，冲突源于网络侧全卡片点击实现。

**当前处理**：Flame SDK 在 dislikeButton 上安装自有 tap 手势，并以官方公共 API
requireGestureRecognizerToFail: 将 Taku/网络注册在该按钮与 ATNativeADView 上的 tap 手势指向 Flame 手势
让路（不移除第三方手势）。真机验证关闭 100% 成功、0 误点击。

**需厂商回答**：
1. 该劫持是否为已知问题？自渲染 + 网络全卡片可点规则下 dislikeButton 的官方冲突处理建议？
2. requireGestureRecognizerToFail 让路是否为厂商认可的兼容方式？

## VENDOR-02 Flame 手势仲裁对平台 dislike 统计/负反馈的影响（P1）

**现象**：Flame 仲裁让路后，Taku 自身对 ✕ 的分类（dislike→didTapCloseButtonInAdView）不再先行触发，
统一关闭由 Flame 受管手势路径交付 onAdClosed。

**需厂商回答**：
1. 仲裁让路是否影响平台侧 dislike/负反馈统计上报？
2. 是否存在官方推荐的"宿主关闭 + 平台统计"两全方案？
3. 统一关闭契约下（宿主收 onAdClosed 即折叠），平台侧是否要求必须先经 dislike 负反馈流程？

**优先级**：P1（涉及平台合规统计与收益结算口径）。

## VENDOR-03 MediaView 挂载正确但素材内容不显示（P0，媒体白屏）

**现象**：个别创意（域信隆家政/济南天伦/京东某条）在自渲染媒体区白屏，但 SDK 已正常触发曝光与收益。
探针证据（Flame 侧遍历媒体子树）：SDMSimpleMediaView 内部 UIImageView 两个均 image=nil、无播放器实例（**注：image=nil 为 Flame 侧观察事实，不等于已证明网络未投递素材；实际使用的容器尺寸不等于已证实满足官方最小尺寸；根因待厂商确认**）、
无任何已加载内容——网络未向该创意的媒体视图投递内容。同轮其他创意同尺寸容器正常出图。

**复现**：测试位 q34584612782 瀑布中特定创意；横版（132×152）与大图（358×201）容器均出现过。

**官方契约核对**：getMediaView 必须调用并挂载 ✓；prepareInfo.mediaView 绑定 ✓；容器尺寸 ≥ 平台最小尺寸
（132×152 / 358×201）；挂载顺序与官方 Demo 一致。

**需厂商回答**：
1. SDMSimpleMediaView 内部两个 UIImageView（+UIVisualEffectView）分别承载什么？image=nil 时预期表现？
2. 何种条件下网络会"投递曝光但不投递素材"？是否与素材合规状态/ad_source_type 相关？
3. 宿主能否在不替换 MediaView 的前提下感知并降级（如隐藏媒体区）？SDK 是否有媒体加载失败回调？

**优先级**：P0（影响信息流观感与广告转化，宿主无降级依据）。

## VENDOR-04 自渲染视频开始/结束回调未收到（P1）

**现象**：视频创意在自渲染媒体区正常播放并完整播完（用户目视），但
didStartPlayingVideoInAdView/didEndPlayingVideoInAdView 从未回调（全程 0 次）。

**官方契约核对**：Flame 侧链路完整——RenderContext 实现了官方签名的 didStart/EndPlayingVideoInAdView，
转发至 Adapter（render-context 归属校验）→ Sink → Impl（Rendered 态守卫）→ 宿主 onAdVideoStart/End。
签名与 ATNativeADDelegate.h 完全一致，转发链每段均有归属校验但无状态性丢弃。

**需厂商回答**：
1. 自渲染 + getMediaView 路径下，视频事件由谁触发（ATNativeADView 内部 or 网络 Adapter）？
2. 酷盈 SDM/KS 播放器（SDMSimpleMediaView/KSVideoAdView）是否接入 Taku 视频事件通道？
3. 官方 Demo 在相同测试位/相同创意下能否收到视频回调？（如厂商复现需要，Flame 可提供完整工程）

**优先级**：P1（公开契约 onAdVideoStart/End 在自渲染路径不可达，文档只能标注平台依赖）。

## VENDOR-05 酷盈摇动提示与 KS 奖励组件的原生布局与生命周期规范（P1）

**现象 A**：SDMAdxShakeView（摇动或点击后跳转三方应用提示条，228×50）位置动态漂移
（三样本 y=54/144.7/392，横版卡上曾覆盖宿主描述与 CTA）。
**现象 B**：KS 激励视频播放中出现"恭喜获得奖励/立即领取"弹窗，覆盖媒体区与 CTA。

**需厂商回答**：
1. SDMAdxShakeView 的定位规则（相对 ADView/MediaView？创意配置？漂移是否为动画？）与官方避让建议？
2. KS 奖励弹窗的触发条件、生命周期、是否可配置关闭？原生信息流位混入激励样式是否为后台配置错误？
3. 宿主合法避让的官方建议（保留空间规范/组件位置 API）。

**当前处理**：Flame 未隐藏/删除/篡改任何受管组件；横版宿主布局预留 36pt 动态带+文案顶带避让；
KS 弹窗 PARTIAL（交互影响未复验）。

**优先级**：P1。

## VENDOR-06 dislikeButton 手势跨 bind 重复注册及清理规范（P2）

**现象**：宿主关闭按钮跨 bind 复用时，Taku 每次 prepare 在按钮上重复注册 tap 手势
（一次绑定后可见多个 UITapGestureRecognizer 累积，Flame 视图树透视实证）。

**当前处理**：Flame 受管手势幂等安装（重绑先移除旧 Flame 手势）；第三方手势不移除，
统一关闭由 Flame 仲裁保证行为正确。

**需厂商回答**：
1. 每次 prepare 重复注册是否为预期？是否有官方清理接口？
2. 长期信息流场景（多轮 bind/teardown）下手势无界增长是否存在资源/行为风险？

**优先级**：P2。

---

## VENDOR-07 用户关闭后迟到收益的计费与归属规范（P2，S5 新增）

**现象（真机日志证据：evidence/ios-native-s2/device/ console-9/10，"revenue dropped" 共 6 次命中）**：用户点 ✕ 关闭后，极少量收益回调仍在该展示已经不可见后到达。Flame SDK 侧已按状态机窗口
（MaterialReady/Rendering/Rendered 之外丢弃）拦截非法窗口收益，但拦截本身基于 Flame 对"可见性"的推断。

**需厂商回答**：
1. 关闭动作后到达的收益回调，Taku 平台侧是否仍会计费/结算？
2. 关闭后收益的官方归属与去重规范？Flame 按窗口丢弃是否与平台结算口径一致？
3. 是否有官方回调顺序保证（onAdClosed vs 收益回调）？

**当前处理**：Flame SDK 状态机窗口守卫（非法窗口收益丢弃 + impressionId 去重）。
**优先级**：P2。
