# 54 · IOS-NATIVE-S6 报告：1.2.0 双线正式发布准备、交付核验及最终授权门禁

| 项 | 值 |
|---|---|
| SDK 分支 HEAD | **44885b6**（=origin；S6 文档提交后为准，见 §13） |
| 产品源码基线 | c425276（E 类 DEBUG 门控） |
| 测试/候选构建基线 | ae5114b |
| 客户示例修复 | 9c412e3（自足化） |
| 正式基线 | release/ios-dual-line @ bf29abc（本地=origin，fetch 复核零并行推进） |
| Demo | 98d6bd1（未动） |
| 结论 | S6-01~S6-13 准备门禁全 PASS；**S6-14 = WAITING_FOR_OWNER** |

## S6-01 最终 Git 基线 ✓

fetch 后实测：SDK HEAD=origin=44885b6；release 双端=bf29abc（无并行推进）；bf29abc 为 HEAD 直系祖先；工作区除已登记签名补丁（Demo 仓）外零未说明改动。提交谱系与 53 号报告完全一致（c425276 产品 / ae5114b 测试+候选 / 9c412e3 示例 / 44885b6 报告），本轮新增仅文档/证据提交（见 §13）。

## S6-02/03 双示例真实编译链接 ✓

最小客户工程（xcodegen，iOS 13 经典生命周期，pods 接入 AnyThinkiOS 6.5.84 + 候选 xcframework——等同真实 TK 客户链接路径）：

- 交付示例（SHA256：ObjC **876e97ab…** / Swift **b5b99862…**）纳入 host Sources 完整编译
- **BUILD SUCCEEDED**（退出码 0，构建日志 evidence/ios-native-s6/example-link/）
- 链接产物 nm 验证：ObjC 类符号 ✓ + Swift 示例 118 个符号 ✓ + SDK 静态符号（ATNativeADView 等）真实解析 ✓
- 零 Demo 辅助类依赖、零 Internal/Testing 头、零第三方直接调用、iOS 13 部署目标保持、SwiftUI 页面 @available(iOS 14.0, *) 准确标注
- 候选 SDK SHA=4db8bdca…（与 S5 候选一致）

## S6-04 客户文档核验 ✓

手册为 18dd3a9 提交的 250 行完整版（13 章节+13.1 平台差异小节，RELEASE_CANDIDATE）。本轮扫描修正 1 处白屏归因残留（"已知网络侧问题"→"根因待厂商确认"）。7 项禁用口径扫描全部 0 命中；正面必备项（统一关闭/恰好一次/14003/NOT_RUN/CALLBACK_NOT_RECEIVED/NSDecimalNumber/并请求数不强制）全部在文。

## S6-05 1.2.0 版本修改清单（演练验证，未提交）✓

| # | 位置 | 现值 | 目标 |
|---|---|---|---|
| 1 | `flame_sdk_ios/core/FlameConfigManager.m:17` | FLAME_SDK_VERSION = @"1.1.1" | @"1.2.0" |
| 2 | `flame_sdk_ios.podspec:27` | 1.1.1 | 1.2.0 |
| 3 | `flame_sdk_ios_tb.podspec:33` | 1.1.1 | 1.2.0 |
| 4 | `flame_sdk_ios.xcodeproj/project.pbxproj`（4 处） | MARKETING_VERSION = 1.1.1 | 1.2.0 |

隔离 worktree 演练：4 处齐改→tk-static 重建成功（版本产物 SHA=d8a8939f…≠候选 4db8bdca…）→回滚→重建复现 **4db8bdca 逐字节一致（构建确定性双证）**。
**发布提醒（S6-14 批准后必做）**：版本提交后重建的正式产物 SHA 必然不同——届时按 53 号 §6 流程重新核验产物+IPA 门禁，**不得直接沿用候选 SHA**。

## S6-06 双线候选产物及完整 SHA256 ✓

完整清单归档：evidence/ios-native-s6/candidate-sha256-manifest.txt（75 行，逐文件）：

| 产物 | 主二进制 SHA256（完整值在清单文件） |
|主二进制|
| tk-static | 4db8bdcaec3642ec…（完整值见清单） |
| tb-static | e4a794bf114a7deb…（完整值见清单） |
| 目录聚合指纹 | TK 3ee5e91ad204e903… / TB d6f59a3a65a24bb7… |

含：双架构切片（ios-arm64 + x86_64 模拟器）、14 公共 Headers、modulemap、依赖锁版清单（AnyThinkiOS 6.5.84 / ToBid-iOS 5.10.3 / 全 Adapter）、构建日志。

## S6-07 四轮测试证据归档 ✓

evidence/ios-native-s6/test-rounds/：4 轮 xcresult + 4 轮日志（TK 92/0×2、TB 15/0×2，全 exit 0）已归档（6.4MB）。

## S6-08 IPA 门禁及历史超限例外 ✓（冻结 + 例外可延续）

- TK：ΔTOTAL=29,454,438B，**30MB 门禁 PASS**（余量 545,562B；vs 历史 +37,604B）——冻结
- TB：ΔTOTAL=38,253,987B，**超限 8,253,987B**（vs 历史 −69,728B）——**不得标记为满足门禁**
- **例外授权核查**：1.1.1.small.1 发布记录（I3 报告 @513d8db）§5 明确"TB 不达标状态随发布如实呈报（podspec 注释与 release notes 均已明示）"→ **负责人已批准的例外先例成立，本轮可延续同一例外**（延续仍需负责人在本轮确认）
- 版本重建后须重测门禁（见 §6 提醒）；不开展压缩专项、不删源

## S6-09 正式合并预检与执行方案（只读，未执行）✓

fetch 复核：merge-base=bf29abc=release 双端 → **纯 fast-forward、零冲突**（merge-tree 只读预检）。

**合并命令序列（S6-14 批准后执行；目标=批准的完整发布提交）**：

```bash
# 0. （批准后在专项分支补 1.2.0 版本提交：§S6-05 清单 4 处 + Release Notes 转正）
#    假设最终批准提交 = <FINAL_RELEASE_COMMIT>
git fetch origin
git checkout release/ios-dual-line && git pull --ff-only origin release/ios-dual-line
git merge --ff-only <FINAL_RELEASE_COMMIT>
git push origin release/ios-dual-line            # ff-only（禁 --force）
git push distribution release/ios-dual-line      # 双远端（如分发仓同步）
# 合并后：重建双线正式产物 → 按 §S6-05 提醒重核验产物 SHA + IPA 门禁 → 负责人批准 tag
```

公共基础设施变更（Podfile/pbxproj/构建脚本）均属可 ff 内容，无跨任务并行。

## S6-10 合规回滚方案（纠正后）✓

**禁止任何远端分支 reset+强推**。回滚方式（TK/TB 分别适用，版本不可变原则）：

| 层 | 方式 |
|---|
| **客户层（最快）** | 客户 Podfile 重新锁回上一稳定版：TK `pod 'flame_sdk_ios', '1.1.1'`（或 1.1.1.small.1 精确 pin）；TB `pod 'flame_sdk_ios_tb', '1.1.1'`（或 small.1） |
| **源码层** | `git revert` 生成反向提交（不抹历史）；如缺陷在自渲染路径可 revert 该专项提交区间 |
| **分发层** | 分发仓 tag/产物**不可变**——不删除旧版本、不覆盖历史产物；如需止损发布 1.2.1 修复版 |
| **记录** | 发布前记录：双线稳定版本（TK 1.1.1 / 1.1.1.small.1、TB 1.1.1 / 1.1.1.small.1）、产物 SHA（TK fda79093…/TB bfbd044e…）、恢复步骤（本节） |

## S6-11 客户发布说明及交付清单 ✓

- Release Notes：[releases/1.2.0-release-notes.md](releases/1.2.0-release-notes.md)（DRAFT，批准后转正）
- 客户交付清单（B 包）：接入手册 + 示例×2 + 兼容矩阵 + Release Notes；**不含**内部日志/测试凭证/签名配置/私有头/测试源码/厂商单/内部调研
- 内部验收证据包（A 包）：evidence/ios-native-s6/ 全部 + 53/54 号报告

## S6-12 风险决策表（R1–R8 + TB 例外）✓

| # | 风险 | 状态 | SDK 兜底 | 阻发布? | 降险方式 |
|---|---|---|---|---|---|
| **R1** | **媒体白屏但产生曝光（根因/统计准确性待确认）** | 待厂商（VENDOR-03） | 宿主探针降级指引 | 负责人决策 | 限定接入范围 |
| **R2** | **关闭仲裁影响 Taku dislike 统计/负反馈** | 待厂商（VENDOR-02） | require-fail 官方仲裁 API | 负责人决策 | 厂商确认后放开 |
| R3 | KS 视频事件缺失 | 待厂商（VENDOR-04） | — | 否 | 如实披露 |
| R4 | 特殊互动组件（KS 弹窗/酷盈摇条） | PARTIAL | 布局预留 | 否 | 布局预留 |
| R5 | 11 源 NOT_RUN_DEFERRED | 冻结口径 | — | 否 | 实投后针对性验证 |
| R6 | 组图覆盖不足 | 披露 | 多图降级单图 | 否 | 组图位实投 |
| R7 | 第三方手势累积 | 有兜底（100 轮幂等） | 状态机清理 | 否 | 厂商确认 |
| R8 | 关闭后迟到收益 | 有兜底（窗口守卫） | 状态机窗口 | 否 | 厂商确认计费口径 |
| 例外 | TB 30MB 超限 | 沿袭 1.1.1.small.1 明示 | — | 负责人确认 | GroMoreLite 备选（冻结） |

**R1/R2 未获新证据前不得标记解决；ADX/KS 真机验证成果不消除 R1/R2。** 负责人选项（本报告不代选）：
- **A**：暂缓发布，等待关键厂商确认
- **B**：完成发布准备，限定范围有限客户接入（明确范围+暂停条件）
- **C**：关键风险具备接受依据后正式双线发布并逐步推广

## S6-13 正式分支及旧版本保护 ✓

bf29abc 本轮 fetch 复核未动；tag 1.1.1=1584422 / 1.1.1.small.1=e92020d 完好；主仓根目录正式产物零污染（SHA=fda79093…/bfbd044e… 与发布记录一致）；S5 worktree 与 measurement scratch 在归档完成前不清理；归档完成后也不删历史证据。

## S6-14 正式发布授权

**= WAITING_FOR_OWNER**。等待负责人明确批准以下 5 项后方可执行：
1. 正式版本号（建议 1.2.0，候选期 1.2.0-rc.1）
2. TB 历史包体超限例外延续确认
3. R1/R2 高风险处置方式（A/B/C 三选）
4. 是否允许正式合并（§S6-09 命令序列）
5. 是否允许正式发布（tag/pod 发布/客户推广）

未经明确授权不执行正式合并、Tag、发版或线上配置修改。

## 13. 本轮提交与产物

- 本轮新增提交：S6 文档/证据（本报告 + Release Notes 草案 + 手册白屏口径修正 + evidence/ios-native-s6/ 归档），origin 推送随收口执行
- 交付物指针：手册 [FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md](FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md)｜示例 [SelfRenderNativeObjCExample.m](examples/SelfRenderNativeObjCExample.m) / [SelfRenderNativeSwiftExample.swift](examples/SelfRenderNativeSwiftExample.swift)｜Release Notes [releases/1.2.0-release-notes.md](releases/1.2.0-release-notes.md)｜SHA 清单 evidence/ios-native-s6/candidate-sha256-manifest.txt
- 候选产物/测量 scratch/worktree 保留待验收；S6-14 批准前的清理/合并/发版一律不执行
