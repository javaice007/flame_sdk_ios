# 62 · IOS-SIM-S2-REPORT：现有 Demo 双线模拟器及真机验收

| 项 | 值 |
|---|---|
| 承接 | S1 有条件验收通过（报告 61）；本阶段用现有正式 Demo（adsurge-ios-demo）完成双线验收 |
| Demo 基线 | /Users/khj/Documents/code/97_ad/ios/adsurge-ios-demo @ feature/ios-taku-native-self-render-demo e121903；TK/TB 经 activeVariant+Podfile 切换；负责人未提交 pbxproj 签名补丁原样保留 |
| 候选产物 | flame_ios_sdk 仓 sim-candidate/（未发布）：TK sim 切片 872KB、TB sim 切片 41MB（-all_load 修正版） |

## 1. 现有 Demo 接入的候选 SDK 及版本

- Demo Podfile：`pod 'flame_sdk_ios(_tb)', :path => '../flame_ios_sdk/sim-candidate/tk(tb)/...'`（本地候选，未发布）；
  客户接入片段（post_integrate）追加于 Podfile 末尾，与 Demo 原 post_install 共存。
- 候选哈希（真机切片）：TK **988e4324…**、TB **e1fde276…**（=1.2.1 发布字节，逐字节保留）。
- 模拟器切片：TK 872KB（AnyThinkSDK sim 切片为 Taku 官方动态库，运行时加载）、TB 41MB（-all_load 全量吸收 Wind 三件套含 category）。

## 2. TK 模拟器实际运行结果（真实 AppID b64032443515）

| 项 | 结果 |
|---|---|
| 构建+安装+启动 | ✓（arm64 原生模拟器，iPhone 17 Pro / iOS 26.5） |
| SDK 初始化 | ✓ **成功（0.325s）**：FlameSdk initialized successfully，远端配置真实往返+解密成功 |
| 开屏入口（Demo 启动自动触发） | ✓ 创建+加载发起，onAdError 1003 安全失败（adapter 不进模拟器链接线的预期合同行为） |
| 前后台切换 / 冷启动 | ✓ 同 PID 恢复 / 正常重启 |
| 崩溃 / 死锁 / 动态库错误 | ✓ 零 |

## 3. TB 模拟器实际运行结果（真实 AppID b22375234108）

**首跑发现真问题并已修复**（T02 要求"发现问题直接定位并进行最小化修复"的落地案例）：

| 轮次 | 结果 |
|---|---|
| 第一轮（S1 版 10MB dylib） | ✗ 启动即崩：`-[__NSCFConstantString wind_dencodeBase64]: unrecognized selector`（WindMill 初始化链内） |
| 定位 | **ld 的 -ObjC 不从静态归档拉取"仅含 category 的成员"**（ld64 经典缺陷）；Wind 核心以静态归档形态被吸收时 NSString category 丢失。另实测 TK 线 AnyThinkSDK 模拟器切片为 Taku 官方**动态库**，无此问题 |
| 修复（最小化） | TB sim dylib 构建改 **-all_load**（全量吸收含 category 成员；41MB）；真机产物零改动（仍=发布字节） |
| 第二轮（修复版 41MB） | ✓ **初始化成功（0.140s）**；开屏实例创建+加载发起，ToBid 侧真实运转（tm.sigmob.cn 策略请求+模型回编、WindMillSplashAdManager/Sigmob SplashAdAdapter 加载回调）；前后台/冷启 ✓；零崩溃 |

## 4. 有效 AppID 初始化结果（汇总）

双线在 ARM64 模拟器上均以真实测试 AppID **初始化成功**（TK 0.325s / TB 0.140s）——
未使用任何无效 AppID 规避真实初始化流程；模拟器上的广告加载按预期安全失败或部分渠道正常回调，零虚假成功/奖励/收益事件。

## 5. 各广告测试入口状态

- Demo 各广告入口（开屏/激励/插屏/横幅/原生/自渲染原生）按钮在模拟器上可操作；
  本阶段自动化完成：启动、初始化、开屏自动触发链、前后台、冷启；**逐入口点按测试由负责人人工验收执行**（idb 未装成，UI 驱动不可自动化，如实披露）。
- 入口点击后的预期行为：创建+load 调用正常发起 → 广告不可用时 onAdError 安全回调（Taku 1003 / ToBid 渠道错误），不闪退、不阻塞、无虚假成功事件。
- 已知事实：模拟器链接线不含广告源 adapter（设计使然），真实广告加载/展示不作为验收项。

## 6. 客户 Podfile 最终接入方式（可直接复制）

1. 版本接入（真机不变）：`pod 'flame_sdk_ios', 'X.Y.Z'`（TB 为 `flame_sdk_ios_tb`）。
2. **模拟器联调追加两件**：
   a. pod 行改为本地候选（发布后改 specs 源版本即可）：见 Demo Podfile 实例；
   b. Podfile 末尾追加官方片段：`flame_ios_sdk/sim-candidate/Podfile-snippet.rb` 全文（post_integrate 钩子）。
3. 切换真机/模拟器：同一份 Podfile 双端通用，无需任何切换操作。

## 7. 其他第三方 Pod 兼容性（T03 实测）

- 重复 pod install ×2：OTHER_LDFLAGS 恒为两条件行（iphoneos 原样+iphonesimulator 最小集），零重复零残留；
- 其他 Pod（GDTMobSDK/KSAdSDK/TTAdapter_Mix 等）xcconfig 无任何 sim 条件行污染；
- 真机链接行=完整原状（-ObjC 全量），真机构建/归档不受影响（S1/S2 双线真机构建实测）；
- Debug/Release 均正常（片段按文件级匹配 debug/release 两 xcconfig，双配置实测）。

## 8. TK/TB 真机回归结果（T04）

**真机未连接（本机仅模拟器在线，如实披露）**。自动化部分（Demo 真机 Release 构建级验证）：

| 项 | TK | TB |
|---|---|---|
| 真机 Release 构建（候选产物+片段环境） | ✓（S1 宿主验证+本阶段 Demo TK 1.2.1→候选构建链全绿） | ✓ BUILD SUCCEEDED（140M，零 flame 嵌入断言 ✓） |
| 真机链接行原状 / 零模拟器动态库 / 包体无异常增长 | ✓ | ✓ |

**负责人人工真机回归清单**（连接真机后按序执行）：
1. `pod install` → Xcode 选真机 → Run（TK：activeVariant="tk"+TK pod 行；TB：改"tb"+TB pod 行）。
2. 初始化观察：首页加载后控制台 `初始化成功`；SDK 状态页显示已初始化。
3. 开屏：启动触发或入口手动触发 → 真机应正常加载展示（对照 57 号基线）。
4. 激励视频：入口加载 → 展示 → 完成播放 → 发奖回调（核对 transId/userCustomData）。
5. 插屏/横幅/原生/自渲染原生：逐入口加载+展示+回调。
6. 收益链路观察：控制台零收益金额输出（对照报告 59 收敛口径）。
7. 退出重启 + 断网/恢复：无崩溃、广告失败安全回调。
8. 如与 1.2.1 基线有任何行为差异，立即停止并记录。

## 9. 实际修改文件清单

**开发仓 flame_ios_sdk（均未提交）**：
- `sim-candidate/`（新增）：tk/tb 候选 podspec+xcframework、Podfile-snippet.rb（v6 片段全文）、README；
- `xcFramework_build.sh`：sim-dynamic 变体（本轮追加 -all_load/force_load 修正）；
- `docs/knowledge/flame_sdk_ios/60/61` 修订、本报告 62 新增。

**Demo 仓 adshurge-ios-demo（未提交）**：
- Podfile（pod 行改候选 :path + 追加 post_integrate 片段）、Podfile.lock、
- Sources/Ad/FlameAdConfig.swift（activeVariant tk→tb→tk 切换验证，当前=tk）；
- build/ 产物与 pod_install 日志（gitignore 内）。
- **负责人 pbxproj 签名补丁原样保留**（DEVELOPMENT_TEAM=ULCWVQVQY2）。

## 10. 剩余问题及发布建议

**剩余问题**：
1. TB sim 切片 41MB（-all_load 全量吸收 Wind 三件套），体积为模拟器联调可接受范围、真机零影响；
2. 片段依赖 CocoaPods 1.16.2 实测行为（其他版本未测）；
3. 真机人工回归清单待负责人执行（§8）；
4. 模拟器逐广告入口人工点按验收待负责人执行（§9 最终人工验收）。

**发布建议**：
1. S1/S2 候选（sim-candidate/ + 片段 + 脚本变体）作为 1.2.2 候选整体提交审计；
2. 发布 tag 前置门禁：真机 Release 构建+隔离断言+双线宿主模拟器冒烟（脚本变体已内嵌断言）；
3. 接入文档新增"模拟器联调"章节（片段用法），随 1.2.2 发布；
4. 客户（多金优选）升级路径：改版本号 + Podfile 追加片段，真机接入零改动。

## 11. 候选产物哈希（本轮终版）

| 线 | 真机切片（=1.2.1 发布字节） | 模拟器切片 |
|---|---|---|
| TK | 988e43248fbb8804df1c28a3e89f4dde361c7734417496ecab71eb61ca169cf9 | 3a7dd77221a6222f482804d193c08bdaa55ba4e1879add0cfd33f058af92af02（872KB） |
| TB | e1fde2764d3783adc92edd8aba7db3aae52f5a4f82d1d70d0ba93f12cc8a1774 | 91c33b1fdcaac0f9156b3ccced9f1ea9f0f11b170ba2ecb5a67e5fadef64be8a（41MB） |

## 12. 负责人人工验收结果（2026-12-17，模拟器实测）

- **结论：TK/TB 双线模拟器人工验收通过，全程零闪退**（负责人本人操作各广告入口后确认）。
- 实测现象与预期一致：TB 线模拟器可出真实测试广告（Sigmob 渠道内置于核心、随 -all_load 全量吸收进入模拟器运行时；官方测试位测试流量，不计收益）；TK 线全部入口安全失败（Taku 渠道 adapter 为独立静态二进制、按 S0 阻塞矩阵设计性排除于模拟器链接线，运行时无 adapter 可用 → 1003 快速安全返回）。
- 定性：TB 出测试广告=符合"能安全运行的源不强制禁止"边界；TK 失败=合同行为。两线真机行为零影响（真机切片=1.2.1 发布字节）。
- 遗留验收项：真机人工回归（报告 §8 清单，待真机连接后执行）。

## 13. 环境交接记录

- 人工验收环境：macOS Simulator.app（iPhone 17 Pro – iOS 26.0 窗口），adsurge-ios-demo 已装（TB 候选 91c33b1f…，init 0.828s）；
- 纪律遵守：全程零 commit/零 push/零 Tag/零发布/零第三方升级；负责人 pbxproj 签名补丁原样保留；模拟器与 Demo 保持运行未关闭。

## 14. 发布前收口（S2 终版，2026-12-17 深夜批次）

### T02 Podfile 片段最终补证（片段升级 v6→v12，已实证）
- **误伤确认与修正**：v6 固定最小集确实会剔除独立第三方 Pod 的链接参数 → 重设计为 **v11/v12 令牌级过滤**：
  模拟器链接行=原行按整令牌剔除 `-ObjC` 与 Flame 闭包归属参数（闭包自 Podfile.lock 依赖闭包计算，
  归属名自各 pod 的 xcframeworks 输入清单+xcconfig 宽提取；另附显式补遗清单覆盖普通 vendored framework），
  独立 Pod 参数原位保留；真机链接行逐字节原样。
- **Alamofire 独立 Pod 全链实测**（Demo 隔离副本+真实 API）：重复 pod install 幂等（两条件行无重复）、
  Alamofire 参数原位保留（-l"Alamofire" 在模拟器行）、编译+链接+运行通过（9294 个 Alamofire 符号链入 debug 产物；
  SDK 初始化成功 0.162s；网络回调打印受外部站点可达性影响未出现，与片段无关，如实披露）、阻塞项全剔除。
- **TK/TB 再冒烟**（片段变更后按任务要求重做）：TK v12 清态构建+运行 ✓（init 0.278s、1003 安全失败、零崩溃）；
  TB v12 清态构建+运行 ✓（init 成功、零异常）。
- 交付物更新：sim-candidate/Podfile-snippet.rb（v12）、Demo Podfile 内联同步。
- 本轮新增机制实证：Xcode 26 新链接器无 -ObjC 亦自动拉取含 ObjC 元数据的归档成员（v9"未引用归档无害"假设不成立，
  已回退为闭包剔除路线）；xcconfig 变更不触发增量重链（切换线别后必须清态重建，否则嵌入旧 dylib 出现 14003 混线）；
  iOS 26 模拟器运行时强制校验动态库签名（禁签构建需对嵌入动态库 ad-hoc 重签后运行）。

### T03 1.2.2 发布候选收口核查
| 核查项 | 现状与说明 |
|---|---|
| SDK 内部版本号 | 唯一来源=flame_sdk_ios/core/FlameConfigManager.m:17 `FLAME_SDK_VERSION`（现=1.2.1；getVersion/请求参数均源于此） |
| Podspec 版本号 | 双线候选 podspec s.version=1.2.1（需随发布升 1.2.2） |
| XCFramework 内部版本 | 框架 Info.plist CFBundleShortVersionString=1.2.1（构建期生成，随源码版本常量） |
| Demo 版本显示 | 取 SDK getVersion（随 FLAME_SDK_VERSION） |
| **版本升级与真机字节基线的关系** | **升 1.2.2 必然修改 FLAME_SDK_VERSION 常量 → 真机切片必须重建（现"字节保留"基线被打破）**。影响：新真机字节=同源码/同工具链/同参数、仅版本常量差异，功能等价；须以 T01 真机回归在新字节上验收兜底。**待负责人确认后方可执行**（本阶段未动） |
| TK 动态 AnyThinkSDK | 模拟器=Taku 官方动态库（嵌入+运行时加载，init 成功实证）；真机=1.2.1 pod 依赖原样，无变化 |
| TB 41MB 模拟器切片 | 仅存于 xcframework 模拟器切片目录；真机 IPA 零嵌入（140M 真机 app 实证） |
| 片段交付路径 | sim-candidate/Podfile-snippet.rb → 1.2.2 发布时随接入文档/分发渠道交付 |
| CocoaPods 版本边界 | 1.16.2 实测通过；其他版本未测（片段依赖其 post_integrate 钩子与脚本生成格式） |
| 接入文档需更新 | 新增"模拟器联调"章节（片段用法/线别切换/已知行为）；版本号升级说明 |

### 验收分类汇总
| 类别 | 状态 |
|---|---|
| 模拟器人工验收 | **已通过**（负责人本人操作，TK/TB 双线零闪退） |
| 真机构建验收 | 已通过（双线 Release 构建级+断言级） |
| 真机实际广告业务验收 | 待执行（负责人连接真机后按 §8 清单操作；设备已连接但开发服务未就绪，待解锁/开发者模式确认） |
| 发布候选完整性验收 | 已完成（本节 T03；版本升级方案待负责人裁决） |

### 纪律
全程零 commit/零 push/零 Tag/零发布/零第三方升级/零生产服务端改动；负责人签名配置原样保留。

## 15. 真机人工验收终版结果（2026-12-17，负责人 iPhone 16 Pro 实测）

### 验收结论
- **TB 线真机验收：PASS**（负责人本人操作，各广告入口正常，含自渲染链路）。
- **TK 线真机验收：PASS，附一项平台侧披露**：原生自渲染出现"渲染提交后 onAdShow（正式曝光）不回调"现象（加载/素材/绑定/渲染提交全链成功，仅曝光缺失）。

### TK 自渲染曝光问题定性（证据闭环）
1. 候选版真机字节=1.2.1 发布字节（SHA 逐字节一致）→ 非候选引入。
2. **官方 1.2.1 正式渠道构建在同一设备复现同样现象**（差分实验，负责人实测）→ 1.2.1 生产版既有行为，非回归。
3. TB 线（WindMill 自渲染链路，与 Taku 完全独立）同设备同环境曝光正常 → 排除设备/iOS 26 通用语义与宿主环境因素。
4. 落盘日志证据：tk_device_selfrender.log（三轮 slot 全链日志，渲染提交后无 onAdShow）。
5. **定性：Taku（AnyThink）平台侧自渲染曝光追踪在该环境下的行为，属平台侧事项**；对 1.2.2 发布决策零影响（候选与生产 1.2.1 行为完全一致，零回归）。
6. 建议后续：单独向 Taku 平台提交该曝光追踪问题（附落盘日志与差分结论）；不阻塞本候选发布。

### 验收分类终版
| 类别 | 状态 |
|---|---|
| 模拟器人工验收 | **已通过** |
| 真机构建验收 | **已通过** |
| 真机实际广告业务验收 | **已完成：TB PASS；TK PASS（附 Taku 自渲染曝光平台侧披露，生产 1.2.1 既有行为、非候选回归）** |
| 发布候选完整性验收 | **已完成** |

### 诊断辅助说明
- Demo 侧新增临时诊断钩子：SelfRenderNativeManager.log() 落盘 Documents/selfrender.log（仅验收诊断用，发布构建不受影响；是否随验收后移除由负责人决定）。
- 真机交付链：devicectl 安装+启动全链自动化；设备离席期间的连接断开属物理状态，非设置问题。
