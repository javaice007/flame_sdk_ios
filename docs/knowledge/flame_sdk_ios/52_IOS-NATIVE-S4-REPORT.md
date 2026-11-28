# 52 · IOS-NATIVE-S4 报告：兼容性备案及快速收口（缩围版）

| 项 | 值 |
|---|---|
| SDK | feature/ios-taku-native-self-render @ **4917ff0**（HEAD=origin ✓；产品码=7f7bc92，51 号为纯文档提交） |
| Demo | feature/ios-taku-native-self-render-demo @ **98d6bd1**（HEAD=origin ✓；工作区=已登记 pbxproj 签名补丁，不提交） |
| 基线 | **bf29abc 未动**；未发布、未进 S5 |
| 本轮性质 | 零 SDK 产品源码改动、零 Demo 源码改动；调查 + 文档 + 证据归档 |
| 结论 | **PASS_WITH_DISCLOSURE**（负责人 2026-11-28 决策：取消逐源真机强制门禁，按实际投放数据缩围） |

## 1. 决策依据与范围调整

负责人依据 Taku 后台 2026-11-28 实投数据决策：ADX 180 展示 + 快手 161 展示（合计 341 展示，填充率 99.12%）；腾讯/百度 0 展示。当前实际产生展示的源（ADX/KS）均已有 S2/S3 多轮真机验收证据；未实投源不再作为本版本发布强制门禁，转**兼容性备案 + 按需验证**。

原 S3-CLOSEOUT 全门禁流程（G1–G5，含单条页真机人工验收 G3）由本缩围 S4 取代；G3 真机人工操作不再要求（负责人此前批次 A 已验收同一候选的同一链路）。

## 2. S4-1 源/Adapter 版本盘点（podspec 实测）

TK 线 13 源（AnyThinkiOS 6.5.84 核心 + 11 个 AnyThinkMediation*Adapter + 2 个独立集成源），逐源 Adapter/底层 SDK 版本见 [兼容性矩阵](TAKU-NATIVE-SELF-RENDER-COMPATIBILITY-MATRIX.md)。核对来源：`flame_sdk_ios.podspec` s.dependency 实测 + 1.1.0 口径快照（doc27 §1 矩阵）。

## 3. S4-2/S4-3/S4-4 兼容性矩阵与 NOT_RUN/DEFERRED 标记

交付 [TAKU-NATIVE-SELF-RENDER-COMPATIBILITY-MATRIX.md](TAKU-NATIVE-SELF-RENDER-COMPATIBILITY-MATRIX.md)：

- **VERIFIED_DEVICE（2 源）**：Taku ADX（=酷盈 SDM 同源）、快手 KS（PARTIAL 子项：奖励弹窗、视频事件）
- **NOT_RUN_DEFERRED（11 源）**：GDT/百度/CSJ/GroMore/美数/ZY/Funlink/倍孜/Sigmob + 独立集成 AdGain/FSUnion——明确标注"未真机验证"，不宣称已验证
- 历史 Sigmob 激励、百度开屏等证据均标注 OUT_OF_SCOPE（形态不同，不作为自渲染证据）
- 证据索引：44/50/51 号报告 + console-1..58（94 件）+ 后台实投数据

## 4. S4-5 客户接入文档支持范围

[接入文档](FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md) 新增 **§8 广告源支持范围**：已验证（ADX/KS）、同路径未单独验证（其余 11 源）、已知限制（视频事件/奖励弹窗/摇条 PARTIAL）、逐源详单指向兼容性矩阵。

## 5. S4-6 厂商问题清单更新

[TAKU-NATIVE-SELF-RENDER-VENDOR-ISSUES.md](TAKU-NATIVE-SELF-RENDER-VENDOR-ISSUES.md) 新增 **S4 处置表**：VENDOR-01..06 逐单处置（跟踪项/PARTIAL/风险清单归属）；VENDOR-02/03/04 明确列入发布风险清单。

## 6. 正式发布风险清单（不得删除，不得标已解决）

| # | 风险 | 依据 | 等级 |
|---|---|---|---|
| R1 | **媒体白屏**（MediaView 挂载正确但素材不显示）及其对**曝光准确性**的影响 | VENDOR-03；三例实锤网络侧，探针固化，历史例待复现 | 高 |
| R2 | **关闭手势仲裁对 dislike 统计/负反馈的影响**（didTapClose 仲裁） | VENDOR-02；SDK 侧 require-fail 仲裁不删除第三方手势，统计口径待厂商确认 | 高 |
| R3 | KS 视频开始/结束事件未回调（CALLBACK_NOT_RECEIVED） | VENDOR-04；口径冻结 | 中 |
| R4 | KS 奖励弹窗 / 酷盈摇条横版 PARTIAL | VENDOR-05 | 中 |
| R5 | 11 源未逐源真机验证（NOT_RUN_DEFERRED，实投后按需验证） | 兼容性矩阵 | 中 |
| R6 | 组图素材覆盖有限（实测均为单图形态，未强制获取组图位） | 44 号报告披露 | 中 |
| R7 | 第三方手势累积（跨 bind 注册） | VENDOR-06；SDK 侧 100 轮幂等测试兜底 | 低 |
| R8 | 用户关闭后迟到收益 | R1 修复=收益窗口状态机守卫（MaterialReady/Rendering/Rendered 之外丢弃），残余风险跟踪 | 低 |

## 7. S4-7 轻量核查：S3 最终测试 / 候选身份 / Git 基线

- 双仓 HEAD=origin：SDK 4917ff0 ✓、Demo 98d6bd1 ✓
- 7f7bc92→4917ff0 差异 = 51 号报告纯文档（1 文件 +74 行，零源码）→ **S3-FINAL 的 TK 80/0 + TB 15/0（exit 0，50 号报告）测试结论对最终代码候选继续有效**
- Demo 工作区 = 已登记 pbxproj 签名补丁（真机构建前提，按惯例不提交）+ 未跟踪 p1logs/（临时日志杂物，见 §8）
- bf29abc 三方未动（基线推进属双线发布流程，本专项不触碰）

## 8. 工作区收口披露

- **保留**：pbxproj 签名补丁（com.flame.yls + ULCWVQVQY2 + Automatic，已验证配方，记录于 51 号报告 §5；不含证书/profile，可安全保持不提交）
- **保留**：evidence/ios-native-s2/device/ 94 件验收证据（正式证据，随专项分支提交）
- **清理**：Demo 仓 `p1logs/`（临时日志杂物）——本轮按"清理明确无用的临时杂物"原则处置
- SDK 仓工作区：本轮新增文档外无其他未说明改动

## 9. 回执

```
SDK_FINAL_CODE_SHA=7f7bc92（产品码；分支 HEAD=4917ff0 纯文档）
SDK_REPORT_SHA=52号随本轮提交后补记
DEMO_FINAL_SHA=98d6bd1
ORIGIN_ALIGNMENT=SDK ✓ / Demo ✓（HEAD=origin）
TK_FINAL_HEAD_TEST_COUNT=80（沿用 S3-FINAL @7f7bc92，HEAD 无源码差异）
TK_FINAL_HEAD_TEST_FAILURES=0（TB 15/0 exit 0 同口径）
SWIFT_PUBLIC_API_ONLY=YES（S3-FINAL FINAL-01/02 已验收，本轮零源码改动未回退）
SINGLE_PAGE_FINAL_DEVICE_ACCEPTANCE=沿用批次A（50号报告 A01-A05，候选未变）
SINGLE_PAGE_CLICK_NAV_RETURN=沿用批次A
SINGLE_PAGE_CLOSE_EXACTLY_ONCE=沿用批次A（FLAME_USER_CLOSE 恰一次）
SINGLE_PAGE_CLOSE_FALSE_CLICK=0（44号+VENDOR-01 现状栏）
SINGLE_PAGE_RELOAD=沿用批次A
FEED_REENTRY_FIX_ACCEPTED=YES（51号报告+console-58 8/8）
FEED_STORE_LIFECYCLE_REVIEW=PASS_WITH_DISCLOSURE（51号=页面级实例终局修复；代码级复审并入 S5 前置可选项）
DELAYED_BIND_SESSION_GUARD=sessionId 令牌守卫在位（beginSession/endSession+sessionId 校验）
SIGNING_LOCAL_PATCH_COMMITTED=NO（已登记配方，保持不提交）
WORKTREE_STATUS=SDK 仓干净（本轮文档外零改动）/ Demo 仓=签名补丁+p1logs 已处置
PRODUCTION_BASELINE=bf29abc
RELEASE_EXECUTED=NO
S5_STARTED=NO
REMAINING_BLOCKERS=无阻塞；R1–R8 风险备案（R1/R2 高优先，厂商单 VENDOR-02/03/04 待回复）
S4_FINAL_RESULT=PASS_WITH_DISCLOSURE
```

## 10. 交付物清单

- 本报告（52 号）
- [TAKU-NATIVE-SELF-RENDER-COMPATIBILITY-MATRIX.md](TAKU-NATIVE-SELF-RENDER-COMPATIBILITY-MATRIX.md)（逐源矩阵）
- [TAKU-NATIVE-SELF-RENDER-VENDOR-ISSUES.md](TAKU-NATIVE-SELF-RENDER-VENDOR-ISSUES.md)（+S4 处置表）
- [接入文档 §8](FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md)（客户支持范围）
- [51 号报告](51_IOS-NATIVE-S3-FEED-REENTRY-FIX-REPORT.md)（重进修复，验收依据）

## 11. 后续（待负责人验收及 S5 开工授权）

- 不合并正式双线分支、不发布 SDK、不自行进入 S5
- S5 候选前置项建议：厂商单 VENDOR-02/03/04 厂商回复跟踪；R1 媒体白屏探针数据回捞；实投源扩大后的逐源针对性验证
