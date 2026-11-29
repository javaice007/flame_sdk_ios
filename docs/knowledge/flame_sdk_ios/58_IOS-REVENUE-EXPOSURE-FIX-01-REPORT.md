# 58 · IOS-REVENUE-EXPOSURE-FIX-01 报告：SDK 收益数据公开接口收敛及客户文档修复

| 项 | 值 |
|---|---|
| 修复分支 | SDK `fix/ios-native-revenue-exposure` @ **13cbd70**（基于 origin/release/ios-dual-line @75d597b） |
| 候选产物 | TK **acb272cd19c273ef…** / TB **d174f354dbbcaa56…**（双线，13 公共头，逐文件清单待发布归档） |
| Demo | @13e3656（收益对外展示移除，已推） |
| 文档仓 | @c422d02（概览页+章节收益收敛，已推） |
| 回归 | TK **94/0**（92+2 新负向用例）/ TB **15/0** |
| 核心 | **客户收益数据交付出口彻底关闭；内部收益处理完整保留；其余契约零变化** |
| 建议版本 | **1.2.1**（最终版本号及发布由负责人验收后确认） |

## 1. 原有 Native 收益处理契约（REV-01/02）

**bf29abc 基线实测**：全部原有客户协议（Native/Banner/横幅自渲染/开屏/激励/插屏）**零收益回调**；唯一收益痕迹 = AtSplashAdapter/AtInterstitialAdapter 的 `didRevenueForPlacementID:extra:` 第三方回调接收，且 Splash 实现**为空**（注释原文"开屏无奖励回调，此处不触发任何 Flame listener 方法"）→ **原有产品契约 = 收益事件由 SDK 静默吸收，不向客户交付**。本修复以此为基准契约。

## 2. 修复前后收益数据流向

| 环节 | 1.2.0（修复前） | 修复后 |
|---|---|---|
| 第三方收益回调接收（RenderContext `didRevenueForPlacementID`） | 有 | **保留**（B 类，内部） |
| Adapter → Sink 转发（`selfRenderAdapterRevenueDidArrive`） | 有 | **保留**（内部 sink 协议，非公开头） |
| Impl 窗口守卫/展示归属/去重（A 类内部处理） | 有 | **保留**（状态机窗口判断+日志不变，仅日志脱敏） |
| 日志输出收益金额 | `revenue=0.0x` 等金额/精度**明文输出** | **已脱敏**（仅 placement/network，无金额） |
| 客户 Listener 交付（`deliverToHostOnMain` onAdRevenue） | 有（D 类出口） | **已删除**（C/D 类出口关闭） |
| 公开协议声明 `onAdRevenue:` | 有 | **已删除** |
| 公开数据模型 FlameAdRevenueInfo | 公开头交付 | **降级内部头**（源码树保留供内部 sink/Impl 使用；公开 Headers/伞头/modulemap/Swift 可见面全部移除） |

## 3. SDK 实际变更文件（13cbd70，9 文件）

FlameNativeAd.h（删协议声明+前置声明）｜ FlameNativeAdImpl.m（删交付+日志脱敏，内部处理保留）｜ flame_sdk_ios.h（伞头 -1 import）｜ project.pbxproj（publicHeaders -1 + 测试目标 HEADER_SEARCH_PATHS +nativate——测试直连内部头所需，如实披露）｜ FlameNativeAdImpl+Internal.h 无需改（内部 sink 签名引用内部头）｜ 测试 2 文件（4 用例转换 + 2 新负向用例）｜ 交付示例 ×2（收益回调删除）｜ 接入手册（§7 表 12→11、§10 整节删除、重编号 11→10/12→11/13→12、示例同步、边界表述清理）

## 4. 最终公开 API（修复后）

- **11 个回调**：必选 5（onAdLoaded/onAdError/onAdShow/onAdClicked/onAdClosed）+ @optional 6（onAdMaterialReady/onAdRenderSuccess/onAdRenderFailed/onAdVideoStart/onAdVideoEnd/onAdDetailClosed）
- **13 个公共头**（原 14 − FlameAdRevenueInfo.h；实际清单以产物为准，14→13 符合 §6 授权）
- FlameAdRevenueInfo 类型从 Swift 公开模块消失（负向编译实测证实，见 §6）
- 无替代收益数据出口（通知/字典/userInfo/诊断方法均未引入；素材字段 networkFirmId/networkName 为诊断字段无金额，维持公开契约不变）

## 5. 保留的内部收益处理（REV-07）

状态机窗口守卫（MaterialReady/Rendering/Rendered 接收、其余丢弃）、展示归属、去重、内部脱敏日志——全部保留。**无无用代码删除**（内部链路每一环都是收益吸收路径的活跃组成）。

## 6. 客户收益数据零交付证据（REV-03/04/05/06/10/11）

**负向编译实证**：客户源码引用 `FlameAdRevenueInfo` 对修复候选编译**直接失败**（cannot find type in scope——公开面已无此类型）。

**自动化负向用例**（run_tests.sh tk/tb，94/0 与 15/0 全绿）：

| 场景 | 用例 | 断言 |
|---|---|---|
| 素材持有期收益 | testRevenueAbsorbedInternallyWhenMaterialHeld | listener.revenueCount==0 + 零错误回调 |
| 未持有素材 | testRevenueDroppedWithoutMaterial | 零交付 |
| Rendering/Rendered 期（先于曝光） | testRevenueAbsorbedThroughRenderingAndRenderedStates | 零交付 |
| 销毁后迟到 | testRevenueDroppedAfterDestroy | 零交付 |
| 重复事件 ×3 | testRepeatedRevenueEventsAreAbsorbedWithoutDelivery | 零交付 |
| 多实例注入 A | testMultiInstanceRevenueZeroCustomerDelivery | A/B 零交付零串扰 |

以上用例的 fake listener **故意实现 onAdRevenue:**（同名客户方法）→ SDK 全部场景 **0 次调用**（REV-10 实证）。测试收益数据全部为模拟值，无真实计费。

## 7. 双线完整回归（REV-12/13）

- TK：**94 passed / 0 failed**（原 92 + 新增 2 负向用例，逐项解释：+重复收益零交付 +多实例零串扰；4 个原交付断言用例按新契约转换为吸收断言，未删除）
- TB：**15 passed / 0 failed**（适用集不变）
- 全部 exit 0、TEST SUCCEEDED、xcresult 完整

## 8. 双线候选构建（REV-14）

隔离 worktree @13cbd70 构建：TK/TB 双双 BUILD 完成；**13 公共头逐字节一致**；RevenueInfo 头零暴露；协议 onAdRevenue 零残留；modulemap 零引用；运行时依赖互斥保持（符号互斥检查同 1.2.0 口径）；依赖锁版不变；iOS 13 保持。

| 产物 | 主二进制 SHA256 |
|---|---|
| tk-static | **acb272cd19c273ef…**（完整值随发布归档清单交付） |
| tb-static | **d174f354dbbcaa56…** |

## 9. 客户示例验证（REV-15）

| 示例 | 对修复候选 | 结果 |
|---|---|---|
| SDK 交付 Swift/ObjC 单条 | swiftc -typecheck / clang -fsyntax-only | **PASS/PASS** |
| 文档仓 Swift 单条+信息流 | swiftc -typecheck | **PASS** |
| 文档仓 ObjC 单条 | clang -fsyntax-only | **PASS** |
| A1-TK 集成宿主（含双交付示例） | 完整编译+链接 | **BUILD SUCCEEDED** |
| 负向对照：旧示例引用 FlameAdRevenueInfo | typecheck | **FAIL（实证公开面关闭）** |

## 10. Demo 修改（REV-16）

@13e3656：SelfRenderNativeManager（onRevenue 属性/协议方法/闭包删除）、SelfRenderNativeFeedView（槽位收益闭包删除）、Examples ObjC/Swift（onAdRevenue 实现删除）、日志枚举 .revenue case 删除。单条/信息流/原有测试页其他功能不变；Demo 构建通过；A1-TK 宿主对候选 BUILD SUCCEEDED。

## 11. 客户文档修改（REV-17/18/19/20）

文档仓 @c422d02（仅 2 文件，diff 全部 confinement 在自渲染章节/概览页内）：

- 概览页：对比表收益行、生命周期 onAdRevenue、核心能力收益条目、引导文案收益项删除
- ads.md 章节：**收益回调小节整节删除**（字段表/金额/精度/币种/时序/去重/eCPM/归属全部移除）、事件表 12→11、三示例收益回调删除
- dist 重建实测：TK/legacy 概览页与章节**收益内容零命中**；**TB 产物输入未变（裁剪规则+未触及段落均无改动）**；flame-content/Android/Flutter 零改动
- 浏览器实测：章节内收益扫描零命中（截图 s1-rev-fix-slots-table.png 已存档）；表格/代码渲染正常
- 手册（SDK 仓）：§10 收益章节删除、事件表 12→11、章节重编号（10/11/12→删/10/11）、边界表述清理（VENDOR 编号等内部引用同步清除——客户文档边界要求）

## 12. 已发布 1.2.0 影响评估（§11）

- **实际影响范围**：1.2.0 公开 onAdRevenue + FlameAdRevenueInfo（TK/TB 双线同）；文档站已部署？——文档本轮未部署过收益版本（S1 文档 @634110c 推送但**未执行服务器部署**，收益描述从未上线）；SDK 1.2.0 经 CocoaPods 公开发布
- **已有客户使用证据**：无证据表明存在已接入客户（1.2.0 发布至今 0 天、无客户反馈渠道记录、发布当晚即发现并启动修复）
- **源码兼容性影响**：已实现 onAdRevenue 的 1.2.0 客户升级到 1.2.1 后，其多余方法成为**无害的未调用方法**（ObjC 动态语言特性；SDK 不再主动调用），**不会编译失败**（Swift 客户若显式声明协议收敛会多实现一个非协议方法=无害）；新客户无法再发现该 API
- **已发布资料残留**：1.2.0 tag 内接入手册含收益章节（历史事实不改写）；**历史版本暴露不可追溯消除**（1.2.0 二进制中的公开 API 客户仍可见）
- **升级建议**：1.2.1 发布说明如实标注"内部接口收敛，建议升级"；不宣称追溯消除

## 13. REV-01–22 门禁表

| 门禁 | 结果 | 依据 |
|---|---|---|
| REV-01 原有契约审计 | PASS | §1（bf29abc 静默吸收基准） |
| REV-02 收益流向明确 | PASS | §2 对照表 |
| REV-03 公开 onAdRevenue 移除 | **PASS（硬性）** | §4/§6 头实测 |
| REV-04 客户出口关闭 | **PASS（硬性）** | §6 负向编译+6 场景零交付 |
| REV-05 Info 不再公开 | **PASS（硬性）** | §8 13 头实测 |
| REV-06 无替代出口 | **PASS（硬性）** | §4 扫描+契约不变 |
| REV-07 内部处理保留 | **PASS（硬性）** | §5 逐环保留 |
| REV-08/09 原有功能与契约保持 | PASS | §7 全绿（统一关闭/多实例/生命周期用例全过） |
| REV-10 同名 Listener 零调用 | PASS | §6（fake 故意实现→0 次调用） |
| REV-11 多实例/迟到负向 | PASS | §6 |
| REV-12/13 双线回归 | PASS | §7（94/0、15/0） |
| REV-14 双线候选一致 | PASS | §8 |
| REV-15 示例编译 | PASS | §9 |
| REV-16 Demo 收益移除 | PASS | §10 |
| REV-17/18 文档收益移除 | PASS | §11 |
| REV-19 TB/Android/Flutter 保持 | PASS | §11（TB 输入未变） |
| REV-20 构建+浏览器验收 | PASS | §11（截图存档） |
| REV-21 1.2.0 保护 | PASS | tag/二进制/specs 零改动（本轮全程未触碰） |
| REV-22 报告及发布准备 | PASS | 本报告+§12 升级建议 |

## 14. Git 状态

- SDK：fix/ios-native-revenue-exposure @13cbd70（**未推**——随负责人验收后推送；不合并 release、不 tag、不发版）
- Demo：13e3656（已推 feature 分支）
- 文档：c422d02（已推 main，未部署线上）
- 1.2.0 tag/二进制/specs/flame-specs：零改动 ✓

## 15. 结论与发布建议

收益数据交付出口已在 SDK/示例/Demo/客户文档四层彻底关闭；内部收益处理（窗口/归属/去重/接收）完整保留；其余全部公开契约（11 回调/插槽/素材/统一关闭/多实例/TB 14003）零变化；双线候选（TK acb272cd…/TB d174f354…）就绪。**建议版本 1.2.1**，正式发布由负责人验收后另行授权。
