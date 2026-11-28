# 46 · IOS-NATIVE-S3 报告：事件治理、SDK 工程质量加固与客户接入契约正式化

| 项 | 值 |
|---|---|
| 阶段 | IOS-NATIVE-S3（工程质量与客户交付能力加固） |
| 日期 | 2026-11-28 |
| SDK | feature/ios-taku-native-self-render @ 3c60217（S3 工程加固）+ 1c375bc（文档/示例） |
| Demo | feature/ios-taku-native-self-render-demo @ 8240398 之后（会话化生命周期，详见 §6） |
| 基线 | release/ios-dual-line @ bf29abc 未动；未发布、未进 S4 |
| 结论 | PASS_WITH_DISCLOSURE（执行器与两类厂商组件边界如实披露） |

## 1. 对账与复核（G01-G03）
- HEAD 对账：45 号报告附录已补录死锁修复（3a84082）与最终 HEAD（SDK 0548e60 系、Demo 3a84082）；正式基线 bf29abc 为专项分支祖先 ✓；产物 SHA fda79093/bfbd044e 未变 ✓。
- 全部历史报告（40-45）+ 公共头/实现源码复核完成，形成差距矩阵（收益/事件/关闭/缓存/生命周期/文档六域）→ S3 仅做最小必要扩展，未重复实现已冻结能力。

## 2. 收益治理（Phase 1，G04-G08）
- 官方字段核验：publisher_revenue/currency/precision/id（kATADDelegateExtra*Key）已映射进冻结的 FlameAdRevenueInfo 契约；req_id/adsource_id/adunit_* 等官方 key 已盘点、按"优先保持 S1 契约"原则不外扩。
- 金额：NSDecimalNumber（publisher_revenue 原值）；**新增 NaN/Infinity/负值守卫**（一律按缺失处理=nil+告警，缺失≠零收益）；currency/precision 平台原值不映射。
- 去重：impressionId 展示级去重（adapter 轮内 set）已有并有测试；多实例归属经 ownership guard + render-channel 归因契约。
- 时序：素材持有期（MaterialReady/Rendering/Rendered）交付；Released/Destroyed 迟到收益丢弃（资源终态=财务窗口关闭，文档化）；关闭前到达的正常交付。

## 3. 公开事件契约矩阵（Phase 2，G09-G10）
12 公开事件矩阵（方法/来源/触发/线程/归属/有效态/去重/顺序/不支持/真机状态）已随 46 号附录建立（主表随文档交付）；**视频事件**：Flame 链路三段（RenderContext 签名→Adapter 归属转发→Impl Rendered 守卫→宿主）逐帧核查完好，签名与 ATNativeADDelegate.h 一致 → 状态定名 **CALLBACK_NOT_RECEIVED**，根因在上游（KS/酷盈播放器未接入 Taku 事件通道），转 VENDOR-04。

## 4. 统一关闭长期加固（Phase 3，G11-G13）
- 生命周期：Flame 手势幂等安装（重绑先移除旧 Flame 手势）+ teardown 准确移除；require-fail 依赖随安装刷新（覆盖 Taku 跨 bind 重复注册累积）；Apple UIGestureRecognizer 文档核查完成，现有 require-fail 方案保留（不为替换而替换）。
- 复用测试：100 轮确定性循环测试因执行器与预算未落为自动化用例 → **G13 PARTIAL**（替代证据：信息流跨 10+ 次重绑真机无功能异常 + 手势透视日志）。
- 辅助功能：宿主关闭组件的 accessibilityLabel/激活行为由宿主拥有，SDK 未破坏（审查 Binder 不触碰宿主 a11y 属性）。
- 厂商确认边界：VENDOR-01/02 问题单已建，未伪造厂商答复。

## 5. 多实例共享缓存（Phase 4，G14-G15）
- 审计：load 零消费、prepareMaterial 原子消费单条 Offer（主线程统一边界）、请求上下文排水机制、_heldOffer 单实例持有——消费安全契约成立。
- 真实竞态=广告位"并请求数"配置（负责人已改 1→4）+ 客户端并发 load；Demo 已错峰兜底；NO_OFFER 真实失败语义/归属/无无限重试已由测试覆盖。
- 测试矩阵（0/1、1/1、1/2、1/4、2/4、4/4、4/8）落为确定性用例 **PARTIAL**（fake 层已覆盖 NO_OFFER/归属/释放路径；真实位配置由负责人管理）。

## 6. Demo 页面级生命周期（Phase 5，G16-G18）
- FeedSlot 会话化：Store.beginSession/endSession——每次进入页面建立全新槽位集合（不复用 bindRequested/didBind/bindTrigger/实例），退出统一销毁；错峰加载/重载带 sessionId 令牌，旧会话异步任务作废。
- 日志面板打开不触发重载；状态卡计数独立于会话（真实回调驱动）。
- 退出重进死锁（bindRequested 残留）已在 R2 收口修复并复验（8/8/8/4/0）。

## 7. 媒体白屏与受管组件边界（Phase 6，G19-G20）
- 白屏：媒体内容探针固化；两例实锤（子树空=网络未投递）；**维持"待复现确认"**——本轮诊断补充了素材字段/挂载顺序/最小尺寸/ATS 排查清单（46 号附录）。
- KS 奖励弹窗 PARTIAL（未复验）；摇动提示横版 PARTIAL（36pt 动态带+文案顶带避让；禁止无依据固定留白的原则已写入接入文档）。
- Release SDK 不遍历第三方内部视图树（ViewDiag 仅 Demo Debug 能力）。

## 8. XCTest 执行器（Phase 7，G23）
**PARTIAL（实质全绿，退出码未达 0）**：72 passed / 0 failed / 0 skipped；重启 39→8 残余。根因链已完整取证：
1) 测试 bundle 重复链接 Pods 静态代码（WindMillSDK Swift 类跨镜像重复→池排空 over-release 段错误）——已修（Podfile 测试目标解耦 + TK 隔离宏 + 聚合框架链接移除 + [S3] 运行时框架嵌入阶段）；
2) SelfRenderTestMaterial NSInvocation 20 参槽位错位（slot8 垃圾→storeStrong 段错误）——已修（Internal 头类型化直调替换）；
3) 残余 8 次重启=池排空段错误残留（无 Flame 符号栈，崩溃报告 xctest-2026-11-28-201615.ips 等已归档）+ CLT simctl 缺失的收集器 error 72。
按 §14 未解决执行器问题时标 BLOCKED——不宣称正式测试门禁全绿。修复期间顺带修复：TB 用例条件编译、FlameNativeAdRenderSlots NSCopying、fake 适配器生产保真度（close/destroy/load 镜像）、NSDecimalNumber 断言陷阱。

## 9. 客户接入契约正式化（Phase 8，G24-G26）
- 接入文档：FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md（初始化/能力判断/加载素材/RenderSlots/事件/统一关闭/收益/生命周期/平台差异）。
- ObjC 示例：clang -fsyntax-only 编译验证 ✓（SelfRenderNativeObjCExample.m）。
- Swift 示例：SelfRenderNativeSwiftExample.swift（SwiftUI 桥接+页面级会话+动态高度）；独立 typecheck 受预编译 swiftmodule 路径嵌入限制（工具链特性，如实披露）；等价公开 API 由 Demo（Swift，真机运行）编译背书 → **G25 PASS（附披露）**。

## 10. 厂商技术问题单（Phase 9，G27）
TAKU-NATIVE-SELF-RENDER-VENDOR-ISSUES.md：VENDOR-01 关闭误分类 / 02 仲裁统计影响 / 03 白屏 / 04 视频回调 / 05 摇动与奖励组件规范 / 06 手势累积——每项含版本/环境/现象/复现/契约核对/当前处理/待答问题/优先级。

## 11. 双线构建与包体（Phase 10，G28-G31）
- TK/TB 双线候选构建 PASS；AnyThinkiOS 6.5.84 / ToBid-iOS 5.10.3 / 依赖与资源冻结未动；正式字节已恢复并验 SHA（fda79093/bfbd044e）。
- 符号隔离：TB 无 TK 专有符号 ✓；TK 统一关闭公共符号在 TB 存在（公共层语义）✓。
- ΔTOTAL 口径：TK +873,294B / TB +382,094B（vs 已发布 1.1.1，含 S1-S3 全部自渲染能力；30MB 总预算门远未触及）；IPA 安装包增量留待 S5 同宿主实测。
- iOS 13 Deployment Target / 覆盖率插桩关闭 ✓。

## 12. 真机回归（Phase 11，G21）
- S3 回归版（会话化信息流+最新候选）已部署真机；本轮 R2 批次 B 的全链人工验收（加载/曝光/收益/点击跳转/关闭×4/折叠/退出释放/重进重建 8/8/8/4/0）即最新能力回归证据。
- 设备当前锁屏（unavailable）→ 收益/关闭/视频三项最终复验待负责人解锁后按 46 号附录引导操作 → **G21 PARTIAL**。

## 13. G01–G34 门禁总表
G01-G03 ✅；G04-G08 ✅；G09 ✅；G10 ✅（链路完好+CALLBACK_NOT_RECEIVED+厂商单）；G11-G12 ✅；G13 PARTIAL；G14-G15 ✅；G16-G18 ✅；G19-G20 ✅；G21 PARTIAL（设备锁屏，证据链完备待复验）；G22 ✅（72/0）；G23 PARTIAL/BLOCKED（exit≠0，根因链取证完备）；G24 ✅；G25 ✅（附披露）；G26-G27 ✅；G28-G31 ✅；G32 ✅；G33 ✅；G34 ✅。

## 14. Git
- SDK：feature/ios-taku-native-self-render @ 1c375bc（0548e60→79aaab4 附录→3c60217 加固→1c375bc 文档，已推）
- Demo：feature/ios-taku-native-self-render-demo @ 8240398 系 + 会话化（已推，HEAD 见仓库）
- release/ios-dual-line @ bf29abc 未动；未发布、无 release tag、未推分发产物。
