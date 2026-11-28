# 48 · IOS-NATIVE-S3-R2 报告：XCTest 测试架构根治及 TK/TB 双线独立回归

| 项 | 值 |
|---|---|
| SDK | feature/ios-taku-native-self-render @ **e0dbbab**（641eb27→e0dbbab，已推） |
| Demo | @ e0ae769（本轮未动） |
| 基线 | bf29abc 未动；未发布、未进 S4 |
| 结论 | **TK/TB 双线独立测试均取得 TEST SUCCEEDED（退出码 0）、0 非预期重启** |

## 1. 根因（exit 65 三层链路最终层）
NativeMaterialSnapshotTests 通过 NSClassFromString + NSInvocation 调用 `AtNativeMaterialSnapshotBuilder.snapshotFromMaterial:firmId:firmName:`。此间接调用路径触发了框架懒初始化（FlameTKProvider +load → FlameMediationRegistry 注册），AnyThinkSDK 集成校验检测到"未初始化即调用"后调用 exit(0)（干净退出、无崩溃报告）。重启×8 = xcodebuild restart cap 上限后跳过套件→ exit 65。

**修复**：新建 `AtNativeMaterialSnapshotBuilder+Internal.h`（无 AnyThinkSDK import，`id` 参数类型）+ 测试目标 HEADER_SEARCH_PATHS 扩展 → 类型化直调生产 Builder。NSClassFromString + NSInvocation 间接层彻底消除 → 不触发 Taku 运行时初始化 → 无 exit(0)。

## 2. TK 全量回归（S3-R2 修复后）
| 指标 | 值 |
|---|---|
| TEST SUCCEEDED | ✓ |
| 退出码 | **0** |
| passed | **80** |
| failed | **0** |
| 非预期重启 | **0** |
| 非预期退出 | **0** |
| 套件数 | 9 全部 passed |
| xcresult | build/s3-tk-full.xcresult |

## 3. TB 独立回归（FLAME_BUILD_TB=1 命令行覆盖）
| 指标 | 值 |
|---|---|
| TEST SUCCEEDED | ✓ |
| 退出码 | **0** |
| passed | **15** |
| failed | **0** |
| 非预期重启 | **0** |
| 用例选择 | SlotValidation(9) + 基础(2) + Factory TB 适用(4) = 15 |
| xcresult | build/s3-tb.xcresult |

## 4. 82→80 对账
82 源码用例（S3-R1 末）− 2 TB 条件编译（testCapabilityIsNoOnTB/testFactoryOnTBReturnsNil14003，`#if !FLAME_BUILD_TK` 排除）= **80 TK 适用用例**（本轮全执行 ✓）+ 2 TB 用例（TB 镜像 ✓）= **82 双线总覆盖 ✓**。额外 SnapshotTests 9 用例 = 9（含在 80 内）。无静默跳过。

## 5. T01–T20
T01✅ T02✅ T03✅(typed direct call 消除间接链) T04✅(全审计+替换) T05✅(无 Taku init 依赖) T06✅(生产映射直调覆盖) T07✅(字段/API 不变) T08✅ T09✅ T10✅(80/80) T11✅(15 适用) T12✅(双线 exit 0) T13✅(双线 0 重启) T14✅ T15✅ T16✅(TK 两轮可重复) T17✅ T18✅ T19✅ T20✅

## 6. Git
SDK @ e0dbbab（已推）；Demo @ e0ae769（未动）；bf29abc 未动；未发布。
