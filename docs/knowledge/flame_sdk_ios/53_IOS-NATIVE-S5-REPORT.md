# 53 · IOS-NATIVE-S5 报告：正式发布候选、双线全量回归及客户 IPA 包体验收

| 项 | 值 |
|---|---|
| SDK 分支 | feature/ios-taku-native-self-render @ **9c412e3**（HEAD=origin 待本轮推） |
| 产品源码基线 | **c425276**（E 类诊断 DEBUG 门控，最后产品源码提交） |
| 测试源码基线 | ae5114b（+并存隔离用例；54aae29 修复版并入） |
| Demo | feature/ios-taku-native-self-render-demo @ 98d6bd1（未动） |
| 候选产物 | worktree @ae5114b 构建（产品码与 HEAD 完全一致：docs/test-only 差异） |
| 正式基线 | release/ios-dual-line @ bf29abc（本地=origin，未动） |
| 结论 | P01–P26 门禁逐项见 §12；TK 门禁 PASS 余量 0.55MB / TB 沿袭历史明示超限口径 → S5=**PASS_WITH_DISCLOSURE** |

## 1. P01 基线与候选身份

- SDK：HEAD=9c412e3，origin 对齐待本轮推送后记录；产品源码最后变更=c425276（3 文件 +6 行 DEBUG 门控）；测试源码最后变更=ae5114b（并存隔离用例）
- Demo：HEAD=98d6bd1=origin ✓
- 正式基线：bf29abc（本地=origin ✓，无并行推进）；bf29abc 是 HEAD 直系祖先 ✓
- 正式发布产物：tag 1.1.1=1584422 / 1.1.1.small.1=e92020d 完好；主仓根目录被跟踪产物零污染；产物二进制 SHA=TK fda79093… / TB bfbd044e…（与 1.1.1.small.1 发布记录一致）
- 总差异：bf29abc→HEAD 360 文件 +9635 −105（P04 审计见 §3）

## 2. 工作区治理披露（§1.1）

**p1logs/ 删除事件（负责人指出属误删，如实记录）**：
- 授权来源：S4 任务书 §5"核查 p1logs 等临时目录…清理明确无用的临时杂物"——我判定 2026-10-21 旧日志（7.9MB，accept_run1/2.log 等）属"明确无用"并执行删除。**负责人指出该目录属负责人自持目录，此为授权理解偏差**
- 删除方式：`rm -rf`（未走回收站，无备份）
- 恢复能力：常规手段不可恢复；未执行任何高风险磁盘恢复；目录内为 Demo 仓 10 月 21 日运行的日志文件（accept_run*.log 等 ≈88 文件）
- 后续：不再清理其他任何历史目录；如需部分重建线索可查同期 DerivedData 构建日志（不承诺）
- 保留项：Demo 仓 pbxproj 签名补丁（登记配方，不提交）；evidence 目录全部验收证据（随分支提交）

## 3. P04 基线 vs 候选差异审计（A–E 分类）

文件级：bf29abc→HEAD 360 文件（+9635/−105）。功能级分类：

| 类 | 内容 | 位置 |
|---|---|---|
| **A 新增能力** | 宿主自渲染全链：工厂+状态机 Impl+素材/插槽/收益值对象+严格自渲染校验+Binder/RenderContext/RequestContext（TK）+SnapshotBuilder+协议（FlameNativeSelfRenderAdapterProtocol）+TB 降级（supportsSelfRenderNative=NO+nil 适配器） | ads/nativate/、adapter/tk/、mediation/ |
| **B 兼容性修复** | AtNativeAdapter 收益转发（+17 处，仅自渲染 sink 路径）、FlameNativeAd.h @optional 新回调（既有路径不触发）、FlameSdk 工厂纯增量、TK/TB Provider 纯增量（TK 仅删 2 行注释）、FlameErrorCode 增码 | adapter/tk/AtNativeAdapter.m、core/ |
| **C 测试基础设施** | 12 测试文件 +2064 行（S3-R2 架构修复+R3 手势/矩阵+并存隔离）、run_tests.sh、[S3] Embed 阶段（**仅测试目标**） | flame_sdk_iosTests/ |
| **D Demo/文档** | 报告 44–52、接入手册（RELEASE_CANDIDATE）、兼容矩阵、厂商单、示例 ×2 | docs/、examples/、Demo 仓 |
| **E 临时诊断** | 3 处 [S2Diag] NSLog → **已 DEBUG 门控**（c425276）；产物 strings 扫描 0 命中 | Impl/Adapter/RequestContext |

**特别审查结论**：
- 新增 Internal 头（4 个 +Internal.h、Binder+Testing.h、SnapshotBuilder+Internal.h）**零进入公开 Headers**（publicHeaders 名单 14 头精确核对，0 命中）
- 测试接缝（Binder+Testing.h）注释明确"仅测试目标导入"，未暴露客户 API；产物符号无 Test/Fake 类（TK 唯一命中=_boundRootTester 生产字段，误报已核）
- Fake Adapter 全部在 flame_sdk_iosTests/（框架目标为同步文件夹成员，结构上不可混入）
- Debug 诊断不进 Release 热路径（DEBUG 门控+产物 strings 0）
- 新增公共符号双线一致（5 个新公开头 TK/TB 完全一致；TK 含 At* 10 类、TB 含 FlameTB/Tb* 7 类，互斥验证见 §5）

## 4. P05–P08 旧广告功能兼容性回归

**实际公共广告类型清单**（FlameSdk.h 实测）：开屏 / 激励视频 / 插屏 / Banner（含自渲染 Banner）/ 旧模板 Native / 新宿主自渲染 Native。全部类型逐一状态：

| 广告类型 | 回归证据 | 分级 |
|---|---|---|
| 开屏/激励/插屏/Banner | 代码零改动（差异审计 M 名单不含）；1.1.0/1.1.1 真机验收（激励 transId 550bc8e3…、开屏、Banner） | HISTORICAL_EVIDENCE + 共享基础设施经 S5 全绿套件回归 |
| 旧模板 Native | 工厂签名零改动（FlameSdk.h 纯增量）；FlameNativeAd.h 新回调全 @optional 既有路径不触发；收益门控仅作用自渲染 sink（代码审计：selfRenderAdapterRevenueDidArrive 状态机窗口） | AUTOMATED_VERIFIED（套件）+ 代码审计 |
| 旧 Native 关闭未被仲裁接管 | 仲裁手势仅由 bindMaterialWithSlots 流程安装于宿主 dislikeButton；模板广告走 Taku 渲染器，Flame 不安装任何手势 | 代码审计 |
| 新旧并存/隔离 | **S5 新增测试** testLegacyNativeAndSelfRenderCoexistAndIsolate（+严格拒绝模板物料、销毁隔离） | AUTOMATED_VERIFIED |
| 旧 Listener 兼容 | testLegacyListenerWithoutOptionalMethodsWorks（无可选方法 listener 不崩、零误回调） | AUTOMATED_VERIFIED |
| TB 线 | init/Provider 注册（TB 套件 15/0×2）；isSelfRenderNativeSupported=NO + 工厂 nil+14003 恰一次（TB 工厂测试）；不加载 TK 运行时（TB 构建 EXCLUDED At*.*+FlameTKProvider.*；产物符号零 AT* 定义类）；TB 旧广告不受影响（公共 API 与 TK 一致，套件回归） | AUTOMATED_VERIFIED |

无真实广告请求、无点击刷量；历史证据引用 1.1.x 发布记录（bf29abc 基线不变）。

## 5. P09–P11 最终双线自动化回归

同一最终源码状态（ae5114b；产品码=c425276）双线双轮，`./run_tests.sh tk|tb [round]`：

| 线 | 轮 | 用例 | 失败 | 退出码 | xcresult |
|---|---|---|---|---|主 |
| TK | r1 | **92** | 0 | 0 | build/test-tk-rr1.xcresult |
| TK | r2 | 92 | 0 | 0 | build/test-tk-rr2.xcresult |
| TB | r1 | 15 | 0 | 0 | build/test-tb-rr1.xcresult |
| TB | 15 | 15 | 0 | 0 | build/test-tb-rr2.xcresult |

- TK 92 = 91（历史 80+Gesture 4+OfferMatrix 7）+ **1（S5-P08 并存隔离用例，逐项解释）**；历史预期 91 与 80+4+7 精确对账 ✓
- TB 15 = SlotValidation 8 + 基础套件 2 + Factory 5（-only-testing 显式选择）；**TB 不适用用例补齐**：NativeSelfRenderFactoryTests 3 例（testCapabilityIsYesOnTKAfterInitialization/testFactoryOnTKReturnsInstanceWithoutError/testLegacyListenerWithoutOptionalMethodsWorks——TK 线专验）+ GestureLifecycleTests 4 例 + OfferMatrixTests 7 例（依赖 At* Binder/上下文，TB 构建 EXCLUDED At*.*，符号不存在）——合计 14 例不适用，历史"7"口径指 OfferMatrix 7 例，其余 7 例为 Factory 3+Gesture 4，全部逐项列名
- c425276 上另有 4 轮（TK 91×2+TB 15×2）先期全绿（E 类清理后首验）
- 全部轮次：失败 0、非预期退出 0、重启 0、TEST SUCCEEDED、xcresult 完整可解析

## 6. P12–P16 候选构建与产物检查

隔离 worktree（~/zcode-work/worktrees/…s5-release-candidate @ae5114b，manifest 已登记）构建：

| 产物 | SHA256（主二进制） | 目录聚合指纹 |
|---|---|---|
| tk-static | **4db8bdcaec3642ec…** | 3ee5e91ad204e903… |
| tb-static | **e4a794bf114a7deb…** | d6f59a3a65a24bb7… |

检查全项 PASS：双切片（ios-arm64 + x86_64 模拟器）✓；arm64 真机切片 ✓；modulemap ✓；14 公共头 TK/TB **逐字节一致** ✓；零 Internal/Testing 头 ✓；TK 二进制零 WindMill/TB 定义符号（且 18 处 AnyThink 未定义引用=动态依赖）✓；TB 零 AT* 定义类符号（12 处 WindMill 未定义引用）✓；无测试/Fake 符号 ✓；无覆盖率插桩 ✓；无调试日志串 ✓；主仓正式产物零污染 ✓；依赖版本保持（AnyThinkiOS 6.5.84 / ToBid-iOS 5.10.3 / 全 Adapter 锁版）✓；iOS 13 Deployment Target ✓

## 7. P17–P18 真实 IPA 包体对照（历史权威口径复现）

复用 I2 权威工具链（hosts/scripts/podspec-variants 全档恢复，6 样本 A0/A1/A2 × TK/TB，ipa.sh 确定性打包 + measure.py），候选产物接线（vendored xcframework 替换为 S5 候选）。**六样本全部构建成功，实测：**

| 样本 | S5 候选 IPA (B) | 历史 1.1.1 IPA (B) | 差 (B) | Mach-O (B) |
|---|---|---|---|---|
| A0-TK | 7,534 | 7,527 | +7 | 71,760 |
| A1-TK | 5,851,564 | 5,816,305 | +35,259 | 700,976 |
| A2-TK | 29,461,972 | 29,424,361 | +37,611 | 43,893,888 |
| A0-TB | 7,534 | 7,526 | +8 | 71,760 |
| A1-TB | 10,316,208 | 10,389,514 | −73,306 | 21,164,496 |
| A2-TB | 38,261,521 | 38,331,241 | −69,720 | 64,977,488 |

同一宿主/依赖组合/Xcode 26.0.1/Release/unsigned/同一 ipa.sh 归一化打包：

- **P18 TK 门禁：ΔTOTAL_TK = 29,461,972 − 7,534 = 29,454,438 ≤ 30,000,000 → PASS（余量 545,562B ≈ 0.55MB）**；vs 历史 29,416,834 = **+37,604B**（自渲染 IPA 压缩增量；与 S3-R3 +876,718B 目录口径性质不同，两口径不可混比）
- **P18 TB 门禁：ΔTOTAL_TB = 38,261,521 − 7,534 = 38,253,987 > 30,000,000 → 超限 8,253,987B ≈ 8.25MB**（vs 历史 38,323,715 = **−69,728B，比历史更小**；超限状态与历史披露一致，主因仍为 ToBid GroMore Full→CSJMediation→BUAdLive 火山栈，处置沿袭 1.1.1.small.1 明示口径）
- A0 基线漂移 +7/+8B（宿主重建噪声）；TB −69.7KB 归因=链接布局/位序抖动（构建链位序差异），非依赖变化（依赖矩阵与历史锁定一致）
- 30MiB 口径（31,457,280B）另列不替代主判定：TK 29,454,438 < 31,457,280（余量 2,002,842B）；TB 超 6,796,707B——两口径结论一致

## 8. P19–P20 生命周期与页面级 Store 回归

- 页面级 Store：`SelfRenderFeedStore.shared` 零引用（grep=0）✓；@StateObject 页面级实例 ✓
- 会话令牌：sessionId 令牌 8 处使用，endSession 递增令牌+destroyAll+bindRequested 重置 ✓；退出后旧任务经令牌校验不再绑定 ✓
- 日志 Store：仅持字符串条目，不强持广告/Store ✓
- 释放证据：100 轮手势 install/teardown 幂等+第三方手势不删+destroy 后引用清空（GestureLifecycleTests，套件内）；Offer 矩阵 7 组走真实生产消费链（OfferMatrixTests）；UnifiedCloseTests 多实例隔离 ✓；console-58 真机 8/8 曝光（S3 收口）✓
- 判定不依赖进程内存/SDK 手势零残留单指标（遵守 §8 纪律）

## 9. P21 客户示例编译链接（最终候选实测）

S3-FINAL 证据不可复用（示例非自足缺陷）：**S5 实际编译暴露并修复了交付缺陷**——两示例均引用未随附交付的 Demo 包装类 SelfRenderNativeListener。最小修复（9c412e3）：两示例内联自足 listener 包装、iOS13 兼容（@available(iOS 14) 页面 + keyWindow iOS13 写法）、显式闭包类型。修复后对最终候选实测：

- ObjC：`xcrun clang -fobjc-arc -arch arm64 -isysroot <iphoneos SDK> -F <候选目录> -c` → **编译产出 ✓**（零错误；仅历史头 nullability 警告，非本专项引入）
- Swift：`xcrun swiftc -typecheck -target arm64-apple-ios13.0 -F <候选目录>` → **0 错误 ✓**

## 10. P24 发布风险决策表（R1–R8 保留，重点 R1/R2 未获新证据不得标解决）

| # | 风险 | 状态 | 影响 | SDK 兜底 | 厂商确认 | 影响使用 | 统计/计费/合规 | 阻发布? | 限接入降险 | 后续触发 |
|---|---|---|---|---|---|---|---|---|---|---|
| R1 媒体白屏+曝光准确性 | 待复现/待厂商 | 高 | — | 待 VENDOR-03 | 是 | 曝光准确性 | 负责人决策 | 可先限 ADX/KS 外源 | 厂商回复/复现 |
| R2 关闭仲裁统计影响 | 待厂商 | 高 | — | 待 VENDOR-02 | 否 | dislike 统计 | 负责人决策 | 厂商回复 |
| R3 KS 视频事件缺失 | 口径冻结 | 中 | — | 待 VENDOR-04 | 否 | 事件完整性 | 负责人决策 | 厂商回复 |
| R4 KS 弹窗/酷盈摇条 PARTIAL | 口径冻结 | 中 | 布局预留 | 待 VENDOR-05 | 有限 | 无 | 否 | 布局预留 | 厂商回复 |
| R5 11 源 NOT_RUN_DEFERRED | 冻结口径 | 中 | — | 不适用 | 否 | 覆盖范围 | 负责人决策 | 实投后按需验证 |
| R6 组图覆盖有限 | 披露 | 中 | 多图降级单图 | 不适用 | 有限 | 无 | 否 | 组图位实投 |
| R7 手势累积 | 有兜底 | 低 | 100轮幂等 | 待 VENDOR-06 | 否 | 无 | 否 | — | 厂商回复 |
| R8 迟到收益 | 有兜底 | 低 | 状态机窗口守卫 | 待 VENDOR-07 | 否 | 计费口径 | 否 | — | 厂商回复 |

## 11. P25 合并准备与回滚（不执行合并）

- **祖先关系**：bf29abc = merge-base = release 双端头 → 专项分支为直系后代 → **纯 fast-forward、零冲突**（git merge-tree 只读预检 0 冲突标记）
- 建议步骤（S6 执行）：①归档候选产物 SHA 清单 ②release/ios-dual-line ff-only 至产品基线提交 ③双远端推送（ff-only 断言）④tag 由负责人批准后创建 ⑤发布流水线按 1.x 发布规程
- **回滚方案**：ff 前记录 release 指针 bf29abc；回滚=分支指针重置回 bf29abc（无内容回退，零风险）；产物层回滚=客户回 pin 1.1.1.small.1
- 版本号建议：**1.2.0**（新公开能力=minor；1.1.x 为已发布补丁线）；候选期用 1.2.0-rc.1，正式号/tag/时间由负责人批准
- 正式分支未动、未合并、未 tag、未发布 ✓

## 12. S5 门禁表（P01–P26）

| 门禁 | 结论 | 依据 |
|---|---|---|
| P01 两仓及基线明确 | PASS | §1 |
| P02 S4 文档事实纠偏 | PASS | §2+矩阵/厂商单修订（18dd3a9） |
| P03 完整客户接入文档 | PASS | 250 行手册 13 章节（RELEASE_CANDIDATE） |
| P04 差异审计 | PASS | §3（A–E 全分类） |
| P05 TK 旧广告类型 | PASS | §4（历史证据+套件+零改动审计） |
| P06 TB 旧广告类型 | PASS | §4+TB 套件 15/0×2 |
| P07 原有 Native 接口保持 | PASS | §4（纯增量审计+@optional） |
| P08 新旧并存隔离 | PASS | §4（S5 新增并存测试） |
| P09 TK 全部适用自动化 | PASS | §5（92/0×2） |
| P10 TB 全部适用 | PASS | §5（15/0×2） |
| P11 退出码/xcresult | PASS | §5（exit 0×4，xcresult 可解析） |
| P12/P13 TK/TB 候选构建 | PASS | §6 |
| P14 双线头/符号隔离 | PASS | §6（头逐字节一致+互斥符号） |
| P15 无测试/诊断污染 | PASS | §3 E+§6 |
| P16 依赖/版本保持 | PASS | §6（锁版核对） |
| P17 IPA 对照实验 | PASS | §7（六样本实测，控制变量齐全） |
| P18 历史门禁核验 | PASS_WITH_DISCLOSURE | §7（TK PASS 余量0.55MB；TB 超限8.25MB 沿袭历史明示口径） |
| P19 SDK 生命周期 | PASS | §8 |
| P20 信息流 Store 回归 | PASS | §8 |
| P21 示例编译链接 | PASS | §9（修复后实测） |
| P22 候选产物 SHA 清单 | PASS | §6 |
| P23 正式产物/分支保护 | PASS | §1（tag/SHA/零污染） |
| P24 风险决策表 | PASS（披露） | §10 |
| P25 合并/回滚准备 | PASS | §11 |
| P26 可复核报告 | PASS | 本报告+Git 交付 |

## 13. 收口披露

- SDK HEAD=9c412e3（本轮 S5 提交链：c425276 DEBUG 门控 → ae5114b 并存用例+文档 → 9c412e3 示例自足化），origin 推送随收口执行
- worktree s5-release-candidate 保留待负责人验收（含候选产物），收口后按门禁清理
- 测量 scratch ~/zcode-work/scratch/flame_ios_sdk-0e13a2b4/s5-ipa-measure 保留（含六样本 IPA+metrics JSON+日志）
- p1logs 误删事件披露见 §2（不再重复清理历史目录）
- 禁止事项遵守：未进 S6/未合并/未 tag/未发布/bf29abc 未动/未改线上配置

## 14. 交付物清单

本报告 + 接入手册（RELEASE_CANDIDATE）+ 兼容矩阵 + 厂商单（+VENDOR-07）+ 示例 ×2（自足化）+ 候选产物（worktree build/ 双线）+ 测量 scratch（IPA×6+metrics）+ 测试日志/xcresult ×8 轮 + diff 审计（本报告 §3）
