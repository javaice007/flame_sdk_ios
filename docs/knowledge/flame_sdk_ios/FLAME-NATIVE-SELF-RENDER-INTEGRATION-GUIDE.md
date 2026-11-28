# Flame iOS SDK 原生自渲染 · 客户正式接入文档

> 适用版本：Flame iOS SDK 自渲染候选（TK 线，Taku/TopOn 6.5.84；TB 线公共 API 一致但返回 14003 不支持）
> 公开接口：`FlameSdk.createSelfRenderNativeAd` / `FlameSelfRenderNativeAd` / `FlameNativeAdRenderSlots` / `FlameNativeAdMaterial` / `FlameNativeListener`
> 客户**无需 import AnyThink 或调用 Taku 接口**——所有平台兼容由 Flame SDK 承担。

## 1. 初始化与能力判断

按 Flame SDK 标准流程初始化后：

```objc
BOOL supported = [FlameSdk isSelfRenderNativeSupported]; // TK=YES；TB=NO(14003)
```

## 2. 加载与素材（严格自渲染语义）

1. `createSelfRenderNativeAd`（load 零消费）→ 2. `onAdLoaded` → 3. `prepareMaterial`（原子消费一条 Offer）→ 4. `onAdMaterialReady`。
模板/未知物料被拒绝（RENDER_TYPE_MISMATCH 并释放 Offer）。

## 3. 宿主自建卡片 UI 与 RenderSlots

宿主负责：容器、根视图、icon、标题、描述、CTA、媒体槽、**关闭组件**、**广告字样**。

必填 RenderSlots：`containerView` / `adRootView` / `dislikeButton`（合规必填）/ ≥1 个合法 `clickableViews`（不得注册容器、根视图、媒体、关闭钮）；推荐：`mediaSlotView`（视频创意必须）、`titleLabel/descLabel/ctaLabel/iconImageView`、`adMarkSlotView`（缺省时 SDK 兜底角标）。

## 4. 绑定渲染与事件

`bindMaterialWithSlots:` 返回 YES=渲染提交成功（≠曝光，曝光以 `onAdShow` 为准）；NO=失败（A 类可修正重绑/B 类 Offer 作废）。

**统一关闭契约**：用户点击宿主关闭组件 → Flame SDK 完成全部平台兼容、交互、释放、去重 → 客户收到 `onAdClosed` **恰好一次** → 移除卡片/折叠占位即可。客户**不需要**调用 unbindMaterial 实现用户关闭，不需要按素材类型/平台写兼容逻辑。

**不触发 onAdClosed**：unbindMaterial（宿主业务解绑）/ destroy / 页面退出 / 视频结束 / onAdDetailClosed / 加载与渲染失败。

**收益**：`onAdRevenue`，revenue 为 NSDecimalNumber（publisher_revenue 原值，NaN/负值按缺失处理=nil，缺失≠零收益），currency/precision 平台原值，impressionId 展示级去重。收益可能先于 onAdShow 到达。

**视频事件平台依赖**：`onAdVideoStart/End` 在部分网络（酷盈/KS）自渲染路径可能不上报（CALLBACK_NOT_RECEIVED，见厂商问题单），不得以播放器画面推断事件。

## 5. 生命周期
强持有实例；页面退出 `destroy`；`NO_OFFER`（同 placement 并发/缓存不足）= 真实失败，可稍后有限重试；同一广告位多实例请配置广告位并请求数 ≥ 实例数。

## 6. 完整示例
见同目录 `SelfRenderNativeObjCExample.m`（clang -fsyntax-only 编译验证）与 `SelfRenderNativeSwiftExample.swift`（SwiftUI 桥接 + 页面级会话管理器 + 动态高度；等价 API 由 Demo 工程真机验证）。

## 7. 已知平台差异（厂商单见 TAKU-NATIVE-SELF-RENDER-VENDOR-ISSUES.md）
- 部分网络媒体创意可能"已曝光但媒体内容未投递"（白屏），宿主可探针降级；
- 酷盈摇动提示/KS 奖励弹窗为网络受管组件，横版紧凑布局需预留动态空间；
- 12 事件权威矩阵见 46 号报告附录。

## 8. 广告源支持范围（2026-11-29 S4 口径）

**已真机验证**：Taku ADX、快手 KS（多轮真机验收：加载/曝光/点击/关闭/收益全链路）。
**同路径未单独验证**：其余广告源（优量汇 GDT、百度、穿山甲 CSJ、GroMore、美数、ZY、Funlink、倍孜、Sigmob、AdGain、FSUnion）走 Taku 官方自渲染 adapter 路径，与已验证两源同构，**但本版本未逐源真机验证**（NOT_RUN，按实际投放/客户反馈开展针对性验证）。
**已知限制**（详见厂商单与发布风险说明）：KS 视频开始/结束事件未回调（CALLBACK_NOT_RECEIVED）；KS 奖励弹窗、酷盈摇条横版为 PARTIAL。
逐源状态详单：TAKU-NATIVE-SELF-RENDER-COMPATIBILITY-MATRIX.md。
