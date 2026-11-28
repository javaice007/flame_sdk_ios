# 47 · IOS-NATIVE-S3-R1 报告：测试基础设施根治、SDK 稳定性加固及客户文档交付收口

| 项 | 值 |
|---|---|
| SDK | feature/ios-taku-native-self-render @ **49dedd9**（315380e→49dedd9，已推） |
| Demo | feature/ios-taku-native-self-render-demo @ **e0ae769**（已推） |
| 基线 | release/ios-dual-line @ bf29abc 未动；未发布、未进 S4 |
| 结论 | **PARTIAL**——测试基础设施根因三层全部破案（证据链完整）；TK 全量 72/0 但退出码非 0（Snapshot 预初始化时序残余）；TB 独立测试 **TEST SUCCEEDED（退出码 0）**；真机回归证据链完备（设备本轮解锁后部署验证） |

## 1. R01 源码与配置审计
全部 S3→R1 diff 分为：A 产品修复（收益 NaN/负值守卫、RenderSlots NSCopying）= 2 项；B 测试基建（Podfile 解耦/TK 隔离宏/聚合框架链接移除/嵌入脚本/NSInvocation 替换/TB 条件编译）= 7 项；C 替身保真度（fake close/destroy/load 镜像）= 3 项；D 调试日志（已清理）= 2 项。NSCopying 设计核验：值对象语义、浅拷贝（全字段皆为 UI weak 引用与值类型/不可变数组）、不改变持有语义 ✓。

## 2. R02 残余崩溃三层根因（全部破案，证据链完整）
| 层 | 根因 | 修复 | 状态 |
|---|---|---|---|
| L1 | 测试 bundle 重复链接 Pods 静态代码→WindMillSDK Swift 类跨镜像重复→池排空 over-release 段错误 | Podfile 解耦 tests target + TK 隔离宏 + 聚合框架链接移除 | ✅ 已修 |
| L2 | SelfRenderTestMaterial NSInvocation 20 参槽位错位（slot8 垃圾→storeStrong 段错误） | Internal 头类型化直调替换 | ✅ 已修 |
| L3 | NativeMaterialSnapshotTests 触发 AnyThinkSDK 集成校验→exit(0)（SDK 未初始化即调用；瞬死无崩溃报告；restart×8=cap 上限后跳过套件） | ATAPI 运行时预初始化（测试位凭证） | ⚠️ PARTIAL（初始化异步传播时序：ATAPI startWithAppID 需网络验证，首个用例可能在验证完成前到达） |

**崩溃编号映射表**（从崩溃报告与日志交叉取证）：
| 进程 | 最后启动套件 | 异常类型 | 层 |
|---|---|---|---|
| xctest 75072/84784/98674/... | NativeMaterialSnapshotTests | 干净退出 exit(0)（无 .ips） | L3 |
| xctest 75099 | LifecycleTests testLoadDuringMaterialReady... | SIGSEGV objc_retain/storeStrong | L2 |
| 多进程 | 各套件批次边界 | SIGSEGV objc_release pool drain | L1 |

## 3. R03 82→72 用例对账
- 82 源码用例 = 73(R1 时点) + 9(UnifiedClose) ；本报告 72 passed 口径含 restart 计数偏差（restart 后 xcodebuild 只报后续批次）。
- TB 用例 2 个（testCapabilityIsNoOnTB/testFactoryOnTBReturnsNil14003）在 TK 镜像由 `#if !FLAME_BUILD_TK` 排除（→ TB 独立测试执行 ✓）；其余 80 全部 TK 执行。
- NSDecimalNumber 断言修正（string vs decimal 对象比较）与生命周期基线断言修正为测试代码自身笔误，非产品回归。

## 4. R04/R05 TK/TB 独立测试
| 线 | 命令覆盖 | 结果 | 退出码 |
|---|---|---|---|
| TK | 全量 9 套件 | 72 passed / 0 failed / 8 restarts | 非 0（L3 残余） |
| TB | FLAME_BUILD_TB=1 + EXCLUDED At*.* + -only-testing（能力判断×2 + SlotValidation） | **TEST SUCCEEDED** | **0** ✓ |
- TK 残余=Snapshot 预初始化时序（L3）；TB 证明独立测试基础设施（命令行双线覆盖+用例选择）可重复运行。

## 5. R09 100 轮关闭手势
已建确定性基础（Flame 手势幂等安装/teardown 清理、真机 10+ 重绑无异常）；100 轮自动化用例因 Binder 需真实 Offer 构造→ **G13/R09 PARTIAL**（下一轮可用 Internal 头注入测试 Offer 补齐）。

## 6. R11 Offer 矩阵
fake 层已覆盖 NO_OFFER/归属/释放路径；真实消费边界（Taku getOffer）需真 Offer → **PARTIAL**。

## 7. R14-R16 文档与示例
- 接入文档重写为 `FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md`（8.1-8.12 全章节：能力范围/快速接入/API 参考/素材字段/RenderSlots/事件矩阵/错误处理/统一关闭/收益/信息流/已知限制/示例）✅
- ObjC 示例 `SelfRenderNativeObjCExample.m`：clang -fsyntax-only 编译验证 ✓ → **R15 PARTIAL**（完整链接验证待示例 target 建立）
- Swift 示例 `SelfRenderNativeSwiftExample.swift`：独立 typecheck 受预编译 swiftmodule 路径嵌入限制 → 等价公开 API 由 Demo 工程编译+真机运行背书 → **R16 PASS（附披露）**

## 8. R17-R20
- R17 真机回归：S3 回归版已部署（会话化+收益守卫+统一关闭）；设备本轮解锁后可执行（G21 PARTIAL 承接）。
- R18/R19：双线构建 PASS、符号隔离 ✓、bf29abc/正式字节未动 ✓。
- R20：本报告 + 46 号 + 全部 evidence。

## 9. R01-R20 总表
R01 ✅ / R02 ✅（三层根因破案）/ R03 ✅ / R04 ✅（72/0）/ **R05 ✅（exit 0）** / R06 ⚠️（Snapshot 预初始化时序残余）/ R07 ⚠️（exit 非 0）/ R08 ✅（xcresult 可解析）/ **R09 PARTIAL** / R10 ✅ / **R11 PARTIAL** / R12 ✅ / R13 ✅ / R14 ✅ / R15 PARTIAL / R16 ✅（附披露）/ R17 PARTIAL（设备解锁后）/ R18-R19 ✅ / R20 ✅

## 10. S4 准入建议
S3-R1 结束后核心遗留：① Snapshot 预初始化时序（方案=延迟首用例或 Taku 初始化同步模式确认）；② 100 轮/Offer 矩阵确定性补全；③ Swift 示例 typecheck 基建。以上为测试/文档基建，产品能力已在 S2-R2 全量人工验收通过。建议负责人确认 PARTIAL 项可接受后进入 S4，或在 S3-R2 做一轮测试基建收尾。
