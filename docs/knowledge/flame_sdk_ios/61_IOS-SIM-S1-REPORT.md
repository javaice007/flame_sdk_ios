# 61 · IOS-SIM-S1-REPORT：模拟器兼容性修复（S1）

| 项 | 值 |
|---|---|
| 承接 | S0 有条件验收通过（报告 60 + 二十节修订口径）；本阶段交付候选修复，不发布、不 push |
| 基线 | 开发仓 release/ios-dual-line @ c329bbb（1.2.1 发布基线，tag 1.2.1=ed80e15 双仓同提交）；工作区新增未提交改动=xcFramework_build.sh + 报告 60/61 |
| 方案 | **dylib 模拟器切片 + podspec 门禁清除 + 官方接入片段（客户 Podfile 追加 ~15 行）**；同一 Pod 名/同一套 API/零源码改动 |

## 1. 最终采用的修复方案

**三件套**（对客户呈现为同一 Pod、同一套 API）：
1. **候选产物**：xcframework 形态 ios-arm64（=1.2.1 发布字节，100% 保留）+ ios-arm64_x86_64-simulator（新构建 **mh_dylib** fat 切片，
   TK=872KB（AnyThinkSDK 模拟器切片为 Taku 官方动态库，运行时加载，无需吸收）、TB=41MB（-all_load 全量吸收 Wind 三件套含 category-only 成员；10MB 初版因 -ObjC 不拉 category 成员存在 wind_dencodeBase64 selector 缺陷，S2 实测崩溃后修正）。
2. **Flame podspec**：仅追加条件门禁清除行（EXCLUDED_ARCHS/VALID_ARCHS[sdk=iphonesimulator*] 条件行，
   实测可靠覆盖第三方 podspec 注入的 arm64-sim 门禁；podspec 其余内容零改动）。
3. **官方接入片段**（客户 Podfile 追加，post_integrate 钩子）：
   - 聚合 xcconfig 的 OTHER_LDFLAGS 条件化：真机行原样 → OTHER_LDFLAGS[sdk=iphoneos*]；模拟器行=最小集 `-framework flame_sdk_ios -framework OpenSSL`；
   - CocoaPods copy 脚本 SELECT_SLICE_RETVAL 残留变量修复（TB 线必需）；
   - frameworks.sh 注入 install_framework(flame)（模拟器平台守卫包裹，真机零嵌入零体积影响）；
   - 嵌入 filelist 追加 flame 条目（处理无尾换行）。

## 2. 选择原因（对比过程）

- S0 的 B1（按源隔离）经 spike 实测升级：CocoaPods 无按 destination 依赖解析能力，且 FLAGS 类 xcconfig 条件行与无条件行**合并而非替换**（实测），纯 podspec 无法裁剪模拟器链接行 → 必须借助客户 Podfile 钩子。
- `-force_load` 方案被 Xcode 构建系统调度期输入校验阻断（绝对路径成为显式输入，copy phase 未产出即失败）→ 改用 **dylib sim 切片**（framework 搜索路径解析，执行期解析无竞态；且 dylib 整体加载自动触发 +load，无需 force 语义）。
- 模拟器构建的阻塞源（Baidu 无 sim 二进制、GDT/Sigmob adapter 无 arm64-sim、TB Baidu/MTG adapter 仅真机、SigmobAd-iOS podspec 门禁）全部从模拟器**链接行**移除，真机链接行逐字节保留 → 真机业务/依赖/收益链路零改动。

## 3. 实际修改文件清单

**开发仓（工作区改动，未提交）**：
- `xcFramework_build.sh`：新增 `sim-dynamic-tk` / `sim-dynamic-tb` 变体（三段：dylib 双架构构建 → lipo fat → 组装候选 xcframework + 五项断言：真机字节保留/架构/平台/隔离/头文件一致）。既有变体零改动。
- `docs/knowledge/flame_sdk_ios/60_IOS-SIM-S0-REPORT.md`：T01 八项澄清（另加修订记录节）。
- `docs/knowledge/flame_sdk_ios/61_IOS-SIM-S1-REPORT.md`：本报告（新增文件）。

**候选分发物（scratch，未入仓）**：TK/TB 候选 podspec（各追加 user_target_xcconfig 条件行）+ 候选 xcframework ×2。

**客户侧改动（验收环境实测形态）**：客户 Podfile 追加官方 post_integrate 片段（约 15 行），其余零改动。

## 4. TK/TB SDK 产物变化

| 线 | 真机切片 | 模拟器切片（新） |
|---|---|---|
| TK | ios-arm64 **= 988e4324…（与 1.2.1 发布字节逐字节一致）** | ios-arm64_x86_64-simulator fat dylib = f78fa2d1…（868KB，minos：x86_64=13.0/arm64=14.0） |
| TB | ios-arm64 **= e1fde276…（与 1.2.1 发布字节逐字节一致）** | ios-arm64_x86_64-simulator fat dylib = 2c1a362a…（10MB） |

隔离断言双向干净（TK sim 切片零 TB/WindMill 符号；TB sim 切片零 AT*/AnyThink 符号）；13 公共头三切片一致。

## 5. CocoaPods 依赖隔离实现（机制层）

模拟器构建隔离=三层联动：
1. **链接行**：聚合 xcconfig 条件化（官方片段）——模拟器链接行仅 flame + OpenSSL，全部广告源 SDK/Adapter 不进模拟器链接线；
2. **架构门禁**：flame podspec 条件行覆盖清除第三方注入（EXCLUDED/VALID_ARCHS 类条件行实测正确替换，与 FLAGS 类合并行为不同）；
3. **嵌入与复制**：官方片段修 SELECT_SLICE_RETVAL 残留（CocoaPods 1.16.2 脚本缺陷：device-only xcframework 匹配失败后复用上一匹配值）+ 注入 flame 嵌入（平台守卫）+ filelist 补行。
真机构建完全不经过 1/3 的模拟器分支（链接行原样、嵌入守卫跳过）。

## 6. 客户接入方式变化（如实披露）

- **真机接入：零变化**（同一 Pod 名、同一版本号、同一依赖矩阵、同一链接行为）。
- **模拟器联调：需客户 Podfile 追加官方 post_integrate 片段**（约 15 行，随 Flame 接入文档交付）；
  不加片段时模拟器构建维持 1.2.1 现状（第三方阻塞，失败点见报告 60 §二）。
- 片段为纯 Podfile 本地钩子，不改依赖版本、不改服务器、不改其他构建行为；移除片段即回到原状态。
- **是否接受"模拟器联调需追加片段"这一客户侧最小改动 → 交负责人裁决**；不接受则只能等待第三方模拟器切片跟进（无 ETA）。

## 7. 模拟器真实运行结果（T04 双线实测）

环境：iPhone 17 Pro（iOS 26.5 模拟器，Apple M5 Pro 原生 arm64）；双线宿主=xcodegen 消费工程 + 候选产物 + 官方片段；
Podfile 与客户形态一致（specs 源声明 + 单 pod 行 + 片段），无 use_frameworks!。

| 验证项 | TK | TB |
|---|---|---|
| CocoaPods 安装（含片段钩子） | ✓ | ✓ |
| ObjC 头导入 + Swift module 导入 | ✓ | ✓ |
| arm64 模拟器编译+链接（清态） | ✓ BUILD SUCCEEDED | ✓ BUILD SUCCEEDED |
| App 安装（flame dylib 嵌入核验） | ✓ | ✓ |
| 启动 + Swift 导入 + 版本读取（1.2.1） | ✓ | ✓ |
| SDK 初始化（无效 appId → 真实服务端往返） | ✓ callback fail 400 应用不存在 | ✓ 同 |
| 初始化不阻塞判定（16s 轮询收敛） | ✓ | ✓ |
| 开屏/激励/插屏/横幅/原生 五类创建+调用 | ✓ 全部创建成功 | ✓ 同 |
| 广告接口安全失败（onAdError 14000 合同回调） | ✓ 6/6 | ✓ 6/6 |
| 重复创建与销毁 | ✓ | ✓ |
| 零虚假广告事件（load/show/click/reward=0） | ✓ | ✓ |
| 冷启动 + 前后台切换（openurl 往返） | ✓ 同 PID 恢复 | ✓ 同 PID 恢复 |
| 崩溃/死锁/异常日志 | ✓ 零新增崩溃报告 | ✓ 同 |

## 8. 真机基线保护结果（T05）

| 验证项 | TK | TB |
|---|---|---|
| 真机 Release 构建（候选产物+片段环境） | ✓ BUILD SUCCEEDED（清态复验） | ✓ BUILD SUCCEEDED |
| 原有广告依赖完整（依赖版本零变化） | ✓ | ✓ |
| 真机链接行 = 1.2.1 原状（-ObjC 全量） | ✓ | ✓ |
| 公共头/API 零变化（13 头逐字节 diff） | ✓ | ✓ |
| 收益公开接口未恢复（同字节背书） | ✓ | ✓ |
| TK/TB 双向隔离断言 | ✓（真机切片=发布字节） | ✓ |
| 最低 iOS 版本（真机切片 minos 13.0 不变） | ✓ | ✓ |
| 真机最终产物无模拟器二进制（lipo=arm64） | ✓ | ✓ |
| 真机包体零异常增长（flame 不嵌入真机） | ✓ 清态核验 127M | ✓ |
| 模拟器兼容逻辑不进真机链路 | ✓（链接行/嵌入守卫均按平台分支） | ✓ |

注：真机完整广告业务人工验收按任务要求留待 SIM-S2；本阶段真机结果=构建级+断言级。

## 9. 尚未验证事项（如实）

1. **x86_64 模拟器运行验收未做**（切片已含 x86_64 成员、minos 13.0；本阶段未在 Rosetta 目标上跑安装启动——任务不强制）。
2. 真机真机端完整广告业务（init→真实广告位请求→展示→发奖）人工验收未做（SIM-S2）。
3. 模拟器上带合法测试位的真实初始化联调未做（无授权测试参数，维持无效 appId 确定性失败路径）。
4. 无网络场景以"服务器业务错误"路径近似，未做物理断网。
5. 前后台切换以 openurl 往返近似（非物理 Home 键事件）。
6. 片段对 CocoaPods 1.16.2 之外版本、对 use_frameworks! 宿主的兼容性未测。

## 10. 后续 SIM-S2 验收事项（建议）

1. 真机双线完整广告业务人工回归（对照 1.2.1 基线矩阵：init/开屏/激励/插屏/横幅/原生/回调/收益零输出）。
2. x86_64（Rosetta）模拟器安装启动验收（可选）。
3. 片段的官方文档化（接入指引版本+示例 Podfile）与版本化（随 1.2.2 发布）。
4. 发布门禁脚本化（xcFramework_build.sh 新变体断言 + 消费宿主模拟器冒烟）。
5. 客户灰度方案（多金优选升级路径：改版本号+加片段）。

## 11. 交付物与证据

- 候选产物：~/zcode-work/evidence/flame_ios_sdk-fe4b947b/20261217-ios-sim-s1/T03_artifacts/（双线候选 xcframework + SHA256 清单 + 候选 podspec）
- 构建与运行日志：同目录 T04_logs/、T05_logs/；spike 宿主最终 Podfile（官方片段全文）
- 机制实证笔记：T02_spike_findings.md（13 条实测结论）
- 开发仓改动（未提交）：xcFramework_build.sh 新变体、报告 60 修订、本报告
- 纪律：零 push、零 commit、零 Tag 改动、零生产服务端改动、零第三方升级、零发布

## 12. 补充：正式脚本变体冒烟（T06 完成证据）

`./xcFramework_build.sh sim-dynamic-tk`：✅ 全绿（真机字节一致 / fat dylib / 隔离 / 头文件一致 / 产物三切片）。
`./xcFramework_build.sh sim-dynamic-tb`：✅ 全绿（真机切片=e1fde276… 与发布字节一致 / fat dylib / 隔离 / 头文件一致 / 产物三切片；TB sim 切片 41M，-all_load 全量吸收 Wind 三件套含 category 成员）。
变体实施期修复三处：共享 ddata 覆盖（改按架构独立目录）、lipo 断言顺序敏感（改双序正则）、变体引用后置变量（改字面量）。
T06 门禁检查项（切片清单/平台标记/隔离/头文件一致/真机字节保留）已内嵌于变体断言段；消费宿主模拟器冒烟与真机 Release 构建见 §7/§8 实测记录。
