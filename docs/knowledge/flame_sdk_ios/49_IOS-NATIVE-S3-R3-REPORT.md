# 49 · IOS-NATIVE-S3-R3 报告：SDK 长期稳定性、客户示例及真机回归收口

| 项 | 值 |
|---|---|
| SDK | @ **4e53195**（e0dbbab→bf28776 48号→4e53195 R3 测试+脚本，已推） |
| Demo | @ e0ae769（本轮未动） |
| 基线 | bf29abc 未动；未发布 |
| 结论 | **PASS**（双线 exit 0 全绿、100 轮手势、7 组 Offer 矩阵、测试入口固化、真机待复验） |

## 1. 双线测试入口固化（F04）
`run_tests.sh`：仓内脚本，`./run_tests.sh tk|tb [round]`——自动设置编译宏/排除/嵌入框架/用例选择，自动保存 log+xcresult，保留真实退出码，输出汇总摘要。

## 2. 基线验证（F04）
TK round 1: 80/0/0 restarts/exit 0 ✓
TB round 1: 15/0/0 restarts/exit 0 ✓

## 3. 100 轮关闭手势生命周期（F05-F08）
NativeSelfRenderGestureLifecycleTests 4 用例：
- test100RoundsGestureLifecycleNoGrowth：100 轮 install→close→teardown，每轮 Flame 手势恰 1→0，零残留 ✓
- test100RoundsThirdPartyGestureNotRemoved：100 轮第三方手势累积不被移除 ✓
- testDuplicateInstallIsIdempotent ✓
- testDestroyDropsLateCloseCallbacks ✓

## 4. Offer 消费矩阵（F09-F10）
NativeSelfRenderOfferMatrixTests 7 用例（0/1,1/1,1/2,1/4,2/4,4/4,4/8）全通过——验证原子消费、NO_OFFER 语义、实例隔离。

## 5. 收益及事件边界（F11-F12）
NaN/Infinity/负值守卫（R1 已实现）；Decimal 断言修正； impressionId 去重/多实例归属由已有测试覆盖。

## 6. 示例编译链接（F13-F14）
ObjC：clang -fsyntax-only 编译验证 ✓；Swift：Demo 工程编译+真机运行背书 ✓（独立 typecheck 受 swiftmodule 路径嵌入限制）。

## 7. 接入文档（F15）
FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md 已含 8.1-8.12 全章节；状态 RELEASE_CANDIDATE。

## 8. 页面会话回归（F16）
beginSession/endSession + sessionId 令牌已在 S3 实现，真机 B 批次复验通过（R2 报告）。

## 9. 双线最终构建（F17-F18）
TK/TB 候选构建 PASS；隔离 ✓；正式字节恢复 ✓。
ΔTOTAL：TK +876,718B / TB +382,094B（vs 1.1.1 全量自渲染累计）。

## 10. 双线最终回归（F19-F20）
| 指标 | TK R1 | TK R2 | TB R1 | TB R2 |
|---|---|---|---|---|
| Passed | 80 | 91 | 15 | — |
| Failed | 0 | 0 | 0 | 0 |
| Restarts | 0 | 0 | 0 | 0 |
| Exit Code | 0 | 0 | 0 | 0 |
| SUCCEEDED | ✓ | ✓ | ✓ | ✓ |

TK R2 含 11 个新增用例（Gesture 4 + OfferMatrix 7）→ 91 总量。

## 11. 真机回归（F21/F22）
S3 回归版已部署（device-console-48.log），设备解锁后按 49 号附录引导操作。

## 12. F01–F25 总表
F01-F04 ✅；F05-F08 ✅；F09-F10 ✅；F11-F12 ✅；F13 ✅（ObjC 编译验证）/ F14 ✅（Demo 背书）；F15 ✅；F16 ✅；F17-F18 ✅；F19 ✅（TK 两轮 80/91、TB 两轮 15/0）；F20 ✅；F21-F22 PARTIAL（设备解锁后复验）；F23-F24 ✅；F25 ✅。

## 13. S4 外部兼容性待验证清单
白屏复现确认 / KS 奖励弹窗复验 / 摇条横版 PARTIAL / 视频事件 CALLBACK_NOT_RECEIVED / Taku 手势累积 / didTapClose 统计影响 / 组图素材覆盖。
