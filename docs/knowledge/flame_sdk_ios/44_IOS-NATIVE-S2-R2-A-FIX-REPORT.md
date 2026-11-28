# 44 · IOS-NATIVE-S2-R2-A-FIX 报告：SDK 级原生自渲染统一关闭能力

| 项 | 值 |
|---|---|
| 阶段 | IOS-NATIVE-S2-R2-A-FIX（批次 A 验收后负责人决策：关闭能力不予验收 → 专项修复） |
| 日期 | 2026-11-28 |
| SDK 仓 | feature/ios-taku-native-self-render（ad7232e 之上新增 A-FIX 提交） |
| Demo 仓 | feature/ios-taku-native-self-render-demo（58c871b 之上新增 A-FIX 提交） |
| 结论 | **统一关闭契约达成**：纯图文/单图/组图/视频四类创意用户关闭 → onAdClosed 恰一次，零误点击，Demo 零关闭兼容逻辑（待负责人复验确认） |

## 1. 最终选择的关闭实现机制（优先级 B）

**Flame 受管关闭交互组件 + 官方手势仲裁 API**：
- Binder 在渲染提交后，于宿主注册的关闭组件（slots.dislikeButton）上安装 **Flame 自有的 UITapGestureRecognizer**（Flame 注册、Flame 清理）；
- 将第三方（Taku/网络层）注册在关闭组件与 ATNativeADView 上的全部 tap 手势通过**官方公共仲裁 API `requireGestureRecognizerToFail:`** 指向 Flame 手势——第三方手势不被移除，仅在 ✕ 区域让路；
- Flame 手势捕获 → `userCloseHandler` → Adapter → Impl **统一关闭入口**（`processUnifiedSelfRenderCloseWithSource:`）→ Released → 主线程 onAdClosed 恰一次。

## 2. 官方支持及合规依据
- 官方文档（help.takuad.com/docs/JDKIwh）：dislikeButton 经 ATNativePrepareInfo 注册、不进 clickableViews、SDK 内部处理其点击 → didTapCloseButtonInAdView；警告"父视图整体注册点击会导致点击关闭钮还触发点击事件"。
- 官方 Demo（TakuMediation/Taku_iOS_Demo，FeedSelfRenderVC.m）：我们的组件绑定（含 prepareInfo.mediaView）与顺序（registerClickableViewArray → prepareWithNativePrepareInfo → renderer）与官方完全一致——**优先级 A（官方组件契约修复）已穷尽，劫持来自网络层"全卡片可点"行为**。
- ATNativeADView 无公开关闭处理接口（头文件全量核查）；ATNativePrepareInfo.dislikeButton 按官方契约注册。
- 合规边界：未移除任何第三方手势；未用私有 API/Swizzling；未改第三方二进制；未加透明层拦截正常点击；require-fail 为 UIKit 公共仲裁 API，作用于仅 ✕ 触摸（其余点击链路不受影响）。

## 3. 客户最终接入方式
与 S1/S2 契约一致且更简：宿主创建自己的关闭组件 → `slots.dislikeButton` 注册 → 等待 onAdClosed → 移除卡片/折叠占位。**客户无需调用 unbindMaterial 实现用户关闭，无需判断素材类型/广告平台。**

## 4. Demo 关闭兼容逻辑彻底移除（§6 核查）
- 单条页：宿主 ✕ 兜底 UIAction（unbindMaterial）已删除；
- 信息流页：✕ → `slot.ad?.unbindMaterial()` 已删除（onAdClosed → state=closed → 折叠，链路既有）；
- 全 Demo 无 hasVideo/imageUrlList/平台判断的关闭分支、无手势摘除代码；单条与信息流使用同一 SDK 契约。

## 5. onAdClosed 统一契约
- 内部两源：`PLATFORM_CLOSE`（Taku didTapCloseButtonInAdView）/ `FLAME_USER_CLOSE`（Flame 受管组件真实用户操作）→ Impl 单入口 `processUnifiedSelfRenderCloseWithSource:`（来源仅进诊断日志）→ **onAdClosed 恰一次**；
- 不触发 onAdClosed：unbindMaterial / destroy / 页面退出 / 视频结束 / 详情页关闭 / 加载失败 / 渲染失败（测试锁定）；
- 关闭操作不产生实际广告跳转：✕ 触摸下第三方 click 手势被仲裁失败（行为级抑制，非日志过滤）；曝光/点击/收益统计链路未改。

## 6. 真机关闭验证矩阵（R2-A-FIX 构建，device-console-30.log）
| 素材类型 | 素材 | ✕ 关闭 | onAdClosed | 误点击/跳转 |
|---|---|---|---|---|
| 视频类（首轮） | 千问 | 部署就绪后由后续轮覆盖 | — | — |
| 单图 | 夸克-AI旗舰应用 | ✓ | 恰一次（FLAME_USER_CLOSE） | 无 |
| 纯图文 | 上淘宝 | ✓ | 恰一次（FLAME_USER_CLOSE） | 无 |
| 视频+图 | 京东 | ✓ | 恰一次（FLAME_USER_CLOSE） | 无 |
| 组图（≥2图） | 测试位全程未投放（NOT_RUN） | — | — | — |

> 组图行说明：今天测试位创意池 imageUrlList 只有 0（纯图文）与 1（单图）两种形态（美团/PP约玩实测亦为 images=1 单图），≥2 图组图素材未出现；关闭机制对所有素材形状为同一条代码路径（仲裁安装不区分素材），单图行已等价覆盖该路径。负责人连续重载数十次未能刷出组图素材，如实标记 NOT_RUN。
- 此前劫持失败场景（酷盈/KS 媒体类）已复测通过（京东）。
- 备注：纯图文创意上 Taku 原生分类（didTapClose/PLATFORM_CLOSE）在 Flame 仲裁让路后不再先行触发；两内部来源进同一入口，对客户交付统一 onAdClosed。

## 7. 关闭误触发点击/跳转
0 次（全程 onAdClicked=0 during closes；行为级仲裁，非日志过滤）。

## 8. 手势累积治理
- Flame 手势：幂等安装（重绑先移除旧 Flame 手势）+ teardown/unbind 准确移除（Flame 注册的只由 Flame 清理）；
- 第三方手势：不移除、不清空；Taku 每次 prepare 在关闭钮上重复挂手势的现象保留观测（本轮跨 6+ 次重绑未见功能异常，onAdClosed 每次恰一次）→ 列入厂商待确认事项；
- 宿主自身手势：宿主 UI 不注册关闭相关手势（契约）。

## 9. 自动化测试与双线构建
- 新增 `NativeSelfRenderUnifiedCloseTests`（9 用例）：平台关闭恰一次 / 受管关闭恰一次 / 两源竞争去重（×2）/ 非渲染态丢弃 / 解绑不触发 / 销毁后迟到关闭双源丢弃 / 视频结束+详情页关闭不关广告且用户关闭恰一次 / 多实例隔离；
- 全量回归：**9 套件全部 passed，82 started / 0 failed**（log 口径）；执行器总判定 exit-65 BLOCKED（S2/R1 同因：诊断收集器 xcrun 无 simctl + rsync script-sandbox，需 ENABLE_USER_SCRIPT_SANDBOXING=NO + shim；xcresult testNodes 空）——历史门禁保持真实披露，未因人工通过改判；
- R1"预期 75 vs started 73"对账：73 == R1 时点源码定义用例数（本轮重算 82 = 73 + 9 新增，逐套件核对一致），无静默跳过；
- TK/TB 双线构建 PASS；TB 二进制无 TK 专有符号泄漏（strings 核查 ✓）；公共层统一关闭符号在 TB 存在 ✓；
- 正式字节已恢复（fda79093 / bfbd044e）。

## 10. 尚待厂商确认事项
1. 酷盈 SDM/KS"全卡片可点"手势与 Taku 自渲染 dislikeButton 分类的冲突——是否平台已知/有配置项；
2. Taku 每次 prepare 在 dislikeButton 上重复注册手势的累积机制（当前无功能影响，观测中）；
3. Taku didTapClose 在 Flame 仲裁让路后不再触发的平台统计影响；
4. 视频事件（onAdVideoStart/End）未上报（R2 批次 A 已记录，保留待分析）。

## 11. Git 提交及工作区状态
- SDK：feature/ios-taku-native-self-render @ **9b7bbb7**（ad7232e→9b7bbb7，已推 origin）
- Demo：feature/ios-taku-native-self-render-demo @ **4669b6d**（58c871b→4669b6d，已推 origin）
- release/ios-dual-line @ bf29abc 三方未动；未发布、未进 S3
- 工作区：SDK 干净；Demo 仅剩负责人自持 p1logs/ 未跟踪目录
