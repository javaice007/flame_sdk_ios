# 42 · IOS-NATIVE-S2：Taku 原生自渲染核心实现、Demo 接线及首轮真实广告验证

> 日期：2026-11-28　|　SDK 分支：`feature/ios-taku-native-self-render`（S1 @ `456e670` 之上）
> Demo 分支：`feature/ios-taku-native-self-render-demo`（adsurge-ios-demo @ `b790de7` 之上）
> 真机：iPhone 16 Pro（康海军的iPhone），SDK_test 应用，自渲染测试位 **q34584612782**
> 证据：`docs/knowledge/flame_sdk_ios/evidence/ios-native-s2/`

## 0. 双状态结论

- **S2_IMPLEMENTATION_STATUS = PASS**（代码交付 + 内部测试 + 双线构建全绿）
- **S2_REAL_DEVICE_STATUS = PASS（核心闭环）+ PARTIAL（点击/关闭实击）**
  - 真实广告已完整走通：**load → SDK 加载成功 → Offer 消费 → renderType=SelfRender 确认 → 素材获取 → 宿主 UI 构建 → 绑定 → 正式渲染 → 屏幕展示（多轮不同物料：千问/Soul/美团/拼多多）→ SDK 正式曝光回调（didShowNativeAdInAdView → onAdShow）→ 宿主主动解绑 → 资源释放 → 重新加载**
  - 待补：真实点击、SDK 关闭按钮实击（onAdClosed）、收益回调实击（本批素材为图片类未触发；归因通道为 S3 完整实现）——需人工点按或特定素材，见 §M

---

## 1. S1 遗留处理

| S1 遗留 | 本阶段处理 |
|---|---|
| 执行器 TEST FAILED（simctl 不可达） | 根因定位：`xcode-select` 指向 CommandLineTools，其 xcrun 无 simctl；诊断收集器生成该 xcrun。**命令级 shim**（`build/s2-tools-shim/xcrun` 注入 DEVELOPER_DIR）修复；xcresult 已存（1.6MB）。但 xcodebuild 最终判定仍受收集器影响 → 按 S2 任务书口径标记**执行器 BLOCKED**，测试证据以"单轮全量、无重试合并、xcresult + 日志"呈现 |
| 包体增长超估算（+509KB） | 根因查明：**S1 候选被覆盖率插桩**（每个目标文件含 __LLVM_COV/__llvm_prf_*，含未改动的源文件）。修复：构建脚本显式 `ENABLE_CODE_COVERAGE=NO`（`CLANG_CODE_COVERAGE` 不是有效设置名）。修正后 TK +392,272 B / TB +184,160 B，全部可归因自渲染工作（§4） |
| G09（模板拒绝行为级验证） | 真机确认：测试位返回真实自渲染物料走通全链；模板物料拒绝路径未在本轮触发（测试位只配自渲染源）→ 保持 S4 验证项 |

---

## 2. 执行器修复证据

- shim 脚本：`build/s2-tools-shim/xcrun`（命令级 env 注入，未改全局配置）
- 单轮全量：`evidence/ios-native-s2/s1-test-rerun.log` + `build/s2-s1test.xcresult`（1.6MB）
- 全量回归（S1+S2）：`full-regression.log` + `full-regression.xcresult`；**7 套件全部 passed、0 failed**（Lifecycle 23 / Bind 13 / Hierarchy 10 / Snapshot 9 / Slot 9 / Factory 8 / Swift 1 / 模板 2）
- 执行器判定：TEST_EXIT=65（收集器），**未伪装为通过**——门禁按 BLOCKED 口径记录

---

## 3. 包体归因（同配置差分）

同口径 = 同脚本、Xcode 26.0.1、Release、staticlib、DT13。工具链身份：S0 发布与候选均 `sdk 26.0 / minos 13.0`。

| 组（arm64） | 字节 | Δ vs S0 |
|---|---|---|
| S0 发布 TK | 932,864 | — |
| S1 候选（含覆盖插桩） | 1,442,168 | +509,304（其中约 300KB 为插桩，跨全部对象） |
| **S2 候选（无插桩）** | **1,325,136** | **+392,272** |
| S0 发布 TB | 972,464 | — |
| **S2 候选 TB（无插桩）** | **1,156,624** | **+184,160** |

S2 增量构成（TK）：新目标文件 8 个合计 237,732 B（Binder 67,560 / RenderContext 37,656 / RequestContext 30,584 / Material 29,912 / RenderSlots 28,800 / RevenueInfo 15,592 / Validation 13,736 / SnapshotBuilder 13,496）+ Impl +82,328 + Adapter +52,824 + Sdk +5,984 + 零散 <1KB。未改动文件零漂移（AtBannerAdapter 等此前"增长"实为插桩假象）。TB 增量全部来自公共层（Impl/值对象/Validation/Sdk/Provider），TB 适配器零增长——**无 TK 逻辑泄入公共层、无测试代码进候选**。S0 估算 130~190KB 失准原因：未计入 Impl/Adapter 重写与 8 个新目标文件本身。
详细成员差分：`evidence/ios-native-s2/size-attribution-corrected.txt`（另有插桩版 `size-attribution.txt` 存证对照）。

---

## 4. 新增绑定 API 与 Binder

```objc
// FlameSelfRenderNativeAd 追加（S2 冻结）
- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots;
```

同步返回语义（协议文档全文见头文件）：YES=绑定及渲染提交成功（**不等于曝光**，曝光仅以 onAdShow 为准）；NO=失败——A 类（未建第三方资源，可修正插槽重绑，不再消费缓存）与 B 类（已建资源，Offer 作废释放，实例回 Released）区分回调（`onAdRenderFailed` 恰一次）；异步图片/媒体异常不翻转返回值；SDK 关闭组件驱动 onAdClosed 恰一次，宿主无需再 destroy。

Binder：`AtNativeSelfRenderBinder`（TK 专有，One-shot）+ 渲染轮次上下文 `AtNativeSelfRenderRenderContext`（= ATNativeADConfiguration.delegate，展示/点击/关闭/视频/落地页/收益事件在创建时绑定归属，失效即丢弃迟到回调）。复用适配器 `_heldOffer`，**禁止二次 getNativeAdOffer**。状态机扩展：`…MaterialReady → Rendering → Rendered → Released`，Destroyed 终态。

---

## 5. 视图层级（真机验证生效）

```text
containerView（宿主）
└── wrapper（Binder 挂载，含默认"广告"字样兜底；宿主未提供 adMarkSlotView 时）
    └── nativeADView（= embededAdView；renderer 将宿主根视图收编其内）
        └── adRootView（宿主根视图 + 素材组件 + mediaSlot 内挂 SDK mediaView）
```

真机踩坑记录（修一处走一步的 V 系列实测）：① 渲染后把根视图从 nativeADView 拽出挂到 wrapper → SDK 曝光追踪被剪断（didShow 永不到达）→ 修复为**绝不重父级化根视图**，只装 nativeADView；② `prepareInfo.mediaView` 必须绑 getMediaView 返回的 **SDK 视图本体**（曝光/视频追踪挂其上），宿主插槽仅承载；③ SDK mediaView 官方顺序为 renderer **前**挂入；④ `sizeToFit=YES` 对齐官方示例；⑤ **selfRenderMode 从未被置位**（S1 缺陷，§7.1）。

宿主保护（实现 + 单测）：不清容器子视图、不移非本广告视图、根视图重复绑定拒绝（`RootAlreadyBound`）、插槽/点击区必须属于根视图子树、零尺寸根拒绝、根视图≠容器、跨实例视图拒绝。

---

## 6. 素材/图片/多图

- UIImage 优先、URL 走 Taku `ATImageLoader` 异步（**先清后填**——修复真机"重载图片不变"缺陷：旧实现 image!=nil 即跳过，上一条广告的图残留）
- 组图：与 `imageUrlList` 下标对齐填充；**已验证的 SDK 限制**：`ATNativePrepareInfo` 无逐图注册位——组图仅作宿主展示填充，不单独参与 SDK 点击/曝光判定（文档 + Demo 已注明）
- 真机素材刷新验证：连续 4 轮不同物料（千问→Soul→美团→拼多多）文本/图片均正确切换

---

## 7. S1→S2 真机排查实录（V 系列实战产物）

| 现象 | 根因 | 修复 | 回归 |
|---|---|---|---|
| 宿主收到 onAdLoaded 但 Impl 停在 Loading | **selfRenderMode 未置位** → load 走旧路径直转回调，状态机被绕过 | sink setter 联动 + 工厂显式置位 + S2Diag 链路日志 | 全链 state 序列正确（真机日志 §11） |
| 渲染成功但 didShow 永不到达 | 渲染后根视图被拽出 nativeADView，曝光追踪链被剪断 | 不再重父级化；装 nativeADView 本体 | **didShowNativeAdInAdView 12:03:47.606 到达 → onAdShow ✓** |
| 重载后图片不变 | Binder "有图即跳过" + 旧媒体视图叠加 | 先清后填 + 移除旧挂载 | 4 轮物料切换全部正确（用户实测反馈 → 修复） |
| 3 个层级用例崩（nil 入字面量数组） | 弱插槽 nil | 逐个判空追加 | Hierarchy 10/10 passed |

---

## 8. 点击/关闭/事件链路（真机）

- 点击：宿主声明 `clickableViews=[title,desc,cta]`（media/close 不入集合），SDK 接管；未实击（见 §M）
- 曝光：**didShowNativeAdInAdView → onAdShow 已真机到达**（bind 后 ~200ms）
- 视频素材（千问 hasVideo=true）：mediaView 正常挂载、KS 播放器下载/起播日志在案；视频事件待视频类素材实击
- 关闭：SDK dislikeButton 已注册接管（合规一键关闭）；宿主主动 unbind/destroy 不伪造 onAdClosed（单测覆盖）；实击 onAdClosed 待一次人工点按
- 日志证据：`evidence/ios-native-s2/device/device-console-{5..9}.log`（console-9 为最终通过轮，含 S2Diag 全链路）

---

## 9. 收益归属验证（G21）

- 归属通道（load 上下文 match=1）S2Diag 真机日志在案；渲染期通道随 renderContext 就绪
- 本批图片类素材曝光后 **didRevenue 未触发**（0 次）——Taku 收益回调依赖竞价/价格字段，图片类瀑布流素材可能无收益或时序不同；**不猜测、不伪造**，按 S1/S2 契约记录：通道就绪、去重按 impressionId、归属校验代码路径已单测；真实收益事件验证 → S3（完整收益实现）继续
- 多次有效展示的收益：按 impressionId 去重设计保留每展示一条（不同 id 均转发），未实测

---

## 10. Demo 接线（两个页面）

- 分支：`feature/ios-taku-native-self-render-demo`（自 `demo/native-feed-preload-smooth` @ b790de7）
- 候选接入：`local_pods/flame_sdk_ios_s2candidate.podspec`（vendored → SDK build/tk-static 符号链接；**候选身份证明**：Podfile.lock `flame_sdk_ios_s2candidate (1.1.1-s2)`、产物 SHA=构建记录、`FlameAdConfig.nativeSelfRender = q34584612782`）
- 页一 单条：SwiftUI 入口 + UIKit 宿主卡片（icon/标题/描述/CTA/媒体槽/关闭钮）+ 事件日志面板；`SELF_RENDER_AUTO=1` 环境变量启动即自动导航并自动加载（本阶段真机验证即此模式，无需人工点按）
- 页二 信息流：内容行与广告槽交错（横向图文 + 大图两种宿主布局）、每槽独立实例、关闭折叠、页面退出销毁
- 原 Demo 五格式入口与逻辑未动

---

## 11. 真机事件日志（最终通过轮，节选）

```
11:44:37 [AtNativeAdapter] selfRenderSink set → selfRenderMode=1
11:44:37 state: Idle -> Loading (flameId=q34584612782)
11:44:38 [S2Diag] ctx didFinishLoading thread=main invalidated=0
11:44:38 [S2Diag] adapterContext match=1
11:44:38 [S2Diag] Impl.didLoad entered state=1 thread=main
11:44:38 state: Loading -> Ready → onAdLoaded
11:44:38 state: Ready -> MaterialReady → onAdMaterialReady: title=千问… hasVideo=true
11:44:38 state: MaterialReady -> Rendering → [AtNativeBinder] render committed media=YES clickables=3
11:44:38 state: Rendering -> Rendered → onAdRenderSuccess
（重载验证）teardown → load → onAdLoaded → MaterialReady → bind → RenderSuccess
12:03:47 state: Rendering -> Rendered → **onAdShow（SDK didShowNativeAdInAdView）** ✓
```

完整：`evidence/ios-native-s2/device/device-console-9.log`（另 5/6/7/8 为排查轮存证）。

---

## 12. 自动化测试（G26）

- 全量（S1 52 + S2 23 = **75 用例）：7 套件全部 passed、0 failed**（`full-regression.log` / `full-regression.xcresult`；执行器判定仍 65=收集器，按 BLOCKED 口径）
- 新增：Bind 13（状态机/关闭恰一次/A·B 失败类/视频≠关闭/跨实例隔离）、Hierarchy 10（含 nil 槽崩溃回归）
- 兼容回归：旧 Native/旧固定样式/SelfRender Banner/旧 Listener 未实现 optional——既有用例 + Demo 实装验证

---

## 13. 双线构建与依赖（G27/G28/G29/G31）

- tk-static / tb-static PASS（脚本断言含新增 Binder 符号；TB **不含** AtNativeSelfRenderBinder ✓；对侧污染双向 0；无测试类入候选；产品 DT 13.0）
- 依赖冻结：AnyThinkiOS 6.5.84 / ToBid-iOS 5.10.3 / 全部 Adapter 不变；无新增第三方依赖
- 产物候选在 build/；正式发布字节已恢复并 SHA 复核（fda79093…/bfbd044e…）

---

## 14. 包体（G30，四组）

| 组 | TK arm64 | TB arm64 |
|---|---|---|
| S0 发布 | 932,864 | 972,464 |
| S0 同配置重建 | = S0（同脚本同工具链，成员级零漂移已验证） | 同 |
| S1 候选（含插桩假象） | 1,442,168 | 1,398,232 |
| **S2 候选（修正口径）** | **1,325,136（+392,272）** | **1,156,624（+184,160）** |

Demo 初步链接对比未执行（宿主 IPA 对比留 S5）。

---

## 15. G01–G34 验收

| 门禁 | 结果 | 证据 |
|---|---|---|
| G01 分支 | PASS | §17 |
| G02 S1 补验 | PASS | 单轮 75 用例全绿 + xcresult（§2） |
| G03 执行器 | **BLOCKED** | 根因/修复/证据齐备（§2）；判定行未达 SUCCEEDED 属收集器环境问题 |
| G04 包体归因 | PASS | §3 + 成员差分 |
| G05 绑定 API | PASS | §4（双线产物 Headers 一致，Swift 可导入） |
| G06 Offer 消费 | PASS | Binder 复用 _heldOffer，无二次 getNativeAdOffer（代码路径 + 真机一轮一物料） |
| G07 层级 | PASS | 层级校验单测 10/10 + 真机生效 |
| G08 宿主保护 | PASS | 单测 + 真机（容器内容不清） |
| G09 图片素材 | PASS | 先清后填 + 失效防护（token 失效丢弃旧回调） |
| G10 多图 | PASS（限制注明） | 下标对齐 + prepareInfo 无逐图位的 SDK 限制已文档化 |
| G11 MediaView | PASS | 图片/视频两类素材均挂载验证 |
| G12 点击注册 | PASS | 合规集合注册；实击留 §M |
| G13 广告标识 | PASS | wrapper 默认"广告"字样 + SDK logo；截图维度留真机人工核验 |
| G14 一键关闭 | PARTIAL | 组件注册 + teardown 逻辑/单测齐；**实击 onAdClosed 待一次点按** |
| G15 正式渲染 | PASS | rendererWithConfiguration 真机到达 + RenderSuccess |
| G16 生命周期 | PASS | Rendering/Rendered 真机序列 |
| G17 回调归属 | PASS | S2Diag match=1 + 迟到丢弃单测 |
| G18 资源释放 | PASS | teardown 幂等、destroyNative 一次、重绑/关闭/解绑/销毁全验证 |
| G19 曝光 | PASS | **SDK didShow → onAdShow 真机到达** |
| G20 点击/视频事件 | PARTIAL | 代码链路 + 单测齐；实击待 |
| G21 收益归属 | PASS（边界明确） | 通道就绪 + 去重设计；实触 revenue=0 次（图片类素材），留 S3/S4 |
| G22 单条 Demo | PASS | 候选 SDK 接线 + 自动导航验证 |
| G23 信息流 Demo | PASS | 双布局 + 4 槽实例 |
| G24 真机自渲染 | **PASS** | q34584612782 真实源全链闭环（§0/§11） |
| G25 V1–V9 | PASS（逐项落账） | V1 文本绑定=真机要求满足；V2 mediaView 点击=不注册（官方注意事项）；V3 曝光=didShow 到达；V4 logo=SDK 自管+默认字样兜底；V5 诊断字段=日志在案；V6 收益时序=待实触；V7 GDT 参数=未启用（D5）；V8 一次性 Offer=已实现；V9 AutoLayout=自适应验证 |
| G26 自动化测试 | PASS | 7 套件全绿 |
| G27/G28/G29 | PASS | §13 |
| G30 包体复测 | PASS | §14 四组同口径 |
| G31 依赖冻结 | PASS | §13 |
| G32 旧接口保护 | PASS | 旧工厂/旧路径零改动（S1 单测 + Demo 五格式在用） |
| G33 发布保护 | PASS | 未发版/未合并/未改版本号 |
| G34 报告证据 | PASS | 本文档 + evidence/ios-native-s2/ |

---

## 16. 本阶段提交（SDK 仓）

| commit | 内容 |
|---|---|
| `22cb8fc` | fix(ios): S2 真机修正（mode 接线/mediaView 绑定/挂载顺序/先清后填/收益去重/S2Diag/覆盖率构建修复） |
| `459f9df` | test(ios): bind 生命周期 + 层级测试 + scheme 接线 |
| 后续 docs 提交 | 42 号报告 + 证据 + INDEX（hash 见收口输出） |

---

## 17. Git 收口状态

- SDK 仓：专项分支已推送；基线 `release/ios-dual-line` 三方 @ bf29abc 未动；正式产物字节已恢复（SHA 复核）
- Demo 仓：`feature/ios-taku-native-self-render-demo` 提交并推送（见收口输出 hash）；用户原分支 `demo/native-feed-preload-smooth` 与其未跟踪 p1logs/ 未触碰
- 候选产物仅 build/；未发版/未 tag/未改版本号

---

## 18. 外部阻塞与 S3 准入

**待人工/外部**：① 真实点击与 SDK 关闭实击（各一次点按即闭环 G14/G20 剩余半格）；② 收益实触（需带竞价的视频/竞价类素材或 AS 平台源）；③ 信息流页关闭折叠的实机核验。

**S3 准入条件**：S2 报告验收；收益完整实现（字段校验/重复治理/展示级多 revenue）；点击/关闭实击补验；宿主接入文档正式化；信息流多实例回归扩展。
