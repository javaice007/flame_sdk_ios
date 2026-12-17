# 60 · IOS-SIM-S0-REPORT：模拟器兼容性专项调研与技术方案验证

| 项 | 值 |
|---|---|
| 任务定位 | 专项技术调研及隔离 POC 验证（非正式修复阶段）；2026-12-17 多金优选反馈 1.0.1-alpha.4 模拟器"找不到头文件" |
| 仓库基线（已实核） | 开发仓 release/ios-dual-line @ c329bbb（clean）；tag 1.2.1=ed80e15（开发仓/分发仓同一提交）；tag 1.0.1-alpha.4=8b9b9c5（2026-08-31） |
| flame-specs | 本地仓 HEAD=d80e11b；1.2.1 双 spec 与开发仓 podspec 逐字节一致；alpha.4 spec 与分发仓 podspec 零差异 |
| 产物锚点 | 1.2.1 TK arm64=988e4324…、TB arm64=e1fde276…（与 59 号发布报告一致）；分发光两线均恰两切片：ios-arm64 + ios-x86_64-simulator |
| 环境 | macOS 26.6.2 arm64（M5 Pro）/ Xcode 26.0.1（DEVELOPER_DIR 绕过 CLT）/ CocoaPods 1.16.2 / runtime iOS 17.5·26.0·26.5 / Rosetta 可用 |
| 环境阻塞（如实） | 客户代理 ghfast.top 本机 DNS+SSL 双失败（case_a 取证在案）；github 直连不稳定（curl HTTP/2 PROTOCOL_ERROR ×多、大包连接停滞）→ 经本地 Clash 7897 代理后稳定 |
| 结论速览 | Q1 根因=第三方依赖层（非 Flame 产物缺陷）；Q2 是（1.2.1 同型且更重）；Q3=构建脚本显式 ARCHS=x86_64；Q5=Flame 本体可同 Pod 同 API 修复 |

## 一、执行摘要

1. **"找不到头文件"不是 Flame 产物缺陷。** 四个发布包（1.0.1-alpha.4 / 1.2.1 × TK/TB）的伞头文件、13 公共头、模块图在全部切片中齐备且双切片逐字节一致；导出符号集 device==sim 零差异（TK 508/508、TB 440/440）。
2. **根因在第三方依赖层，且已全链实证。** TK 线 SigmobAd-iOS 5.1.3 podspec 双写 `EXCLUDED_ARCHS[sdk=iphonesimulator*]=arm64` 与 `VALID_ARCHS[sdk=iphonesimulator*]=x86_64`（经 user_target_xcconfig 直达宿主 target）；BaiduMobAdSDK 10.070 纯真机静态归档（无任何模拟器成员）；GDT/Sigmob 两个 Taku adapter 仅 x86_64-sim。TB 线 ToBid-iOS 5.10.3 十四个 xcframework 中 WindMillBaiduAdapter、WindMillMTGAdapter 仅真机。
3. **Flame 本体缺 arm64-sim 切片的原因已定位**：xcFramework_build.sh 显式 `ARCHS="x86_64"`（L166/L500），历史设计依据"国产 adapter 只提供 x86_64 模拟器切片"——该依据已过时（ToBid 5.10.2+、CSJ 5.1.0.5+、AnyThinkSDK 6.5.84 等均已有 fat sim 切片）。
4. **方案 A（补 arm64-sim 切片）SDK 侧 POC 双线 PASS**：1.2.1 源码直接产出 arm64-sim 切片，符号集与真机切片零差异，隔离断言双向干净；唯一披露项=arm64-sim minos 自动抬升 14.0。
5. **方案 A/B1 客户侧最小闭环 PASS**：三切片 flame + AnyThinkiOS 平台核心在 arm64-sim 宿主完整链接+启动+初始化链路真实运转（+load 注册、Swift 导入、远端配置请求、400 优雅回调、14000 安全失败、零崩溃）。
6. **B2（纯模拟器 Provider）不必要**：B1 最小形态已被实证，不预设"模拟器统一失败"。

## 二、客户反馈事实与复现矩阵（T02）

客户（多金优选）接入：`pod 'flame_sdk_ios', :git => 'https://ghfast.top/https://github.com/javaice007/flame_sdk_ios.git', :tag => '1.0.1-alpha.4'`；真机正常、模拟器报错（"找不到头文件"），未取得完整 Build Log，客户首错类别=未确认。

四象限复现矩阵（xcodegen 宿主，Podfile 忠实复刻客户/官方路径，无 use_frameworks!）：

| Case | 版本/路径 | 真机 arm64 | sim arm64（原状） | sim x86_64（原状） |
|---|---|---|---|---|
| A 客户代理路径 | alpha.4 via ghfast.top | 环境阻塞 | — | — |
| B alpha.4 官方直连 | alpha.4 via github tag | **PASS** | 未跑（聚合 xcconfig 双门禁原状必挂，见 §六） | **PASS** |
| C 1.2.1 TK（specs） | flame_sdk_ios 1.2.1 | **PASS** | **FAIL：arm64 被聚合 EXCLUDED/VALID_ARCHS 过滤成空架构集** | **FAIL：Undefined symbols x86_64 `_OBJC_CLASS_$_BaiduMobAdVideoView`（AnyThinkBaiduAdapter 引用）** |
| D 1.2.1 TB（specs） | flame_sdk_ios_tb 1.2.1 | **PASS** | 未跑（同型必挂） | **FAIL：CopyXCFrameworks rsync 错（WindMillBaiduAdapter 仅真机切片）** |
| E POC-TK | 1.2.1 TK spec + 三切片 POC xcframework | — | **FAIL（推进到链接）：`ld: framework 'AnyThinkGDTAdapter' not found`** | — |
| F POC-TB | 1.2.1 TB spec + 三切片 POC xcframework | — | **FAIL：CopyXCFrameworks rsync 错（WindMillBaiduAdapter）** | — |
| G POC 隔离裁剪 | POC flame + OpenSSL only | — | 推进到链接，未定义符号全部=设计内 AT* 平台引用（切片选取/编译/链接合同全部正确） | — |
| G2 POC 最小闭环 | POC flame + OpenSSL + AnyThinkiOS | — | **BUILD SUCCEEDED + 模拟器运行 PASS** | — |

四象限真机全 PASS——客户"真机正常"得到 1.2.1 双线实证；模拟器失败全部落在第三方层（详证 §六/§七）。

## 三、XCFramework 与头文件审计（T03，已证实）

对 alpha.4 / 1.2.1 × TK/TB 四包逐项审计（plutil/lipo/vtool/ar 抽取 object 验平台）：

1. 切片构成：四包均恰两切片（ios-arm64 + ios-x86_64-simulator），无 arm64-sim；静态 ar 归档。
2. 平台标记：归档内 object 平台标记正确（IOS/IOSSIMULATOR，minos 13.0；alpha.4 构建于 SDK 26.5、1.2.1 构建于 Xcode 26.0.1/SDK 26.0）。
3. 头文件/模块图：伞头+13 公共头+module.modulemap 全切片齐备，双切片逐字节一致；Swift/ObjC 导入依赖的模块结构完整。
4. 符号集：device vs sim 导出符号集零差异（TK 508/509/508；TB 440/440）。**"找不到头文件"非产物缺陷。**
5. 结论：客户描述无法由产物缺陷解释，标记为**未确认客户首错**（未取得客户 Build Log）；本调研在客户路径上复现出的首错类别见 §二。

## 四、第一条真实编译/链接错误（逐 case）

| Case | 目标 | 第一条真实错误（根因级） | 性质 |
|---|---|---|---|
| B | sim x86_64 | （无错误——BUILD SUCCEEDED） | alpha.4 时代 x86_64-sim 全链可构建 |
| C | sim x86_64 | `Undefined symbols for architecture x86_64: _OBJC_CLASS_$_BaiduMobAdVideoView`（AnyThinkBaiduAdapter 引用） | BaiduMobAdSDK 10.070 无 x86_64 成员 |
| C | sim arm64 | `None of the architectures in ARCHS (arm64) are valid ... VALID_ARCHS (x86_64) ... EXCLUDED_ARCHS (arm64)`（随后嵌入脚本 `ARCHS[@]: unbound variable`） | SigmobAd-iOS 5.1.3 podspec 注入门禁 |
| D | sim x86_64 | `rsync error: WindMillBaiduAdapter.xcframework ... (l)stat: No such file or directory`（CopyXCFrameworks 阶段） | WindMillBaiduAdapter 仅真机切片 |
| E | sim arm64 | `ld: framework 'AnyThinkGDTAdapter' not found` | GDT adapter 无 arm64-sim 切片 |
| F | sim arm64 | `rsync error: WindMillBaiduAdapter.xcframework ... No such file or directory` | TB Baidu 渠道仅真机切片 |

## 五、Flame 为什么缺 arm64-sim 切片（Q3 答案，已证实）

`xcFramework_build.sh`：
- L500（single-binary）/ L166（静态双线）模拟器归档命令显式 `ARCHS="x86_64"`，注释明言依据："AnyThinkBeiZiAdapter / AnyThinkSigmobAdapter 等国产广告 adapter 的 xcframework 只提供 x86_64 模拟器切片（无 arm64 模拟器）"。
- Flame 源码零架构条件编译（TARGET_OS_SIMULATOR/__arm64__/__x86_64__ 均无）、零 EXCLUDED_ARCHS/VALID_ARCHS。
- 历史依据已过时：ToBid 5.10.2+、CSJ 5.1.0.5+、AnyThinkSDK 6.5.84、KSAdSDK/JTAdSDK/OctopusSDK/KuyingSDK/MintegralAdSDK 本体等均已提供 fat sim 刷片；仅剩 Baidu 本体（10.07x 起丢切片）、Taku GDT/Sigmob adapter、ToBid Baidu/MTG adapter 未跟进。

## 六、CocoaPods 架构污染审计（T05，已证实）

**注入链（1.2.1 TK 实测聚合 xcconfig）**：
- SigmobAd-iOS 5.1.3 podspec：`EXCLUDED_ARCHS[sdk=iphonesimulator*]=arm64` + `VALID_ARCHS=arm64 x86_64` + `VALID_ARCHS[sdk=iphoneos*]=arm64` + `VALID_ARCHS[sdk=iphonesimulator*]=x86_64`（pod_target + user_target 双写，直达宿主）。
- AnyThinkiOS 6.5.84 官方 spec 允许 arm64-sim（VALID_ARCHS 含 arm64），但聚合合并时被 SigmobAd-iOS 更严值覆盖。
- FunlinkSDK podspec：`EXCLUDED_ARCHS[sdk=iphonesimulator*] = i`（破损值，实际无效）；GDTMobSDK 4.16.10 同写 EXCLUDED arm64 + 老式切片（i386_x86_64-sim）。
- alpha.4 聚合 xcconfig 同型（ToBid-iOS-RC 5.5.6 + 私有 sigmob adapter + GDTMobSDK + FunlinkSDK）→ alpha.4 客户宿主同样被门禁锁死 arm64-sim。
- TB 线聚合（GDTMobSDK + MintegralAdSDK 写入）同型。

**CocoaPods 切片选择行为**：xcframework 按 SDK 级选片（iphonesimulator→x86_64-sim 切片），arm64 构建链接时框架二进制无对应架构 → `framework not found` 或 rsync (l)stat 错。

## 七、TK/TB 依赖架构矩阵（T04，实测 Podfile.lock+二进制）

**TK 线（1.2.1，27 pods）**：
| 层 | 切片状态 |
|---|---|
| fat sim（arm64+x86_64）✅ | AnyThinkSDK 6.5.84、AdGainSDK/AdGainSDKTakuAdapter、Ads-CN BUAdSDK/BUAdLive/BUAdTestMeasurement 7.8.0.5、SmartdigimktCNSDK 6.5.90、AnyThink Baidu/BeiZi/Funlink/Gromore/KuaiShou/MS/ZY/TTAdapter_Mix adapter、BeiZiSDK-iOS 5.5.6.0、FSUnionAdSDK、KSAdSDK 5.9.10.1、OctopusSDK 2.6.10.7（ZY 线形态） |
| 仅 x86_64-sim | AnyThinkMediationGDTAdapter 4.16.10.2.0、AnyThinkMediationSigmobAdapter 5.1.3.2.0（arm64-sim 链接 `framework not found`） |
| 纯真机（无任何 sim） | BaiduMobAdSDK 10.070（单一 arm64 静态归档，LC_VERSION_MIN_IPHONEOS） |
| podspec 注入门禁 | SigmobAd-iOS 5.1.3（EXCLUDED+VALID_ARCHS 双门禁）、FunlinkSDK（破损值 "i"）、GDTMobSDK（EXCLUDED+老式切片） |

**TK 线结论**：arm64-sim 阻塞=门禁注入（SigmobAd-iOS）+ GDT/Sigmob adapter 无切片 + Baidu 本体无切片；x86_64-sim 阻塞=BaiduMobAdSDK 10.070 丢切片回归。

**TB 线（1.2.1，59 pods）**：
| 层 | 状态 |
|---|---|
| Core 三件套 fat sim ✅ | WindMillSDK/WindSDK/WindFoundation（5.10.3；与官方"5.10.2 起含 sim 双架构切片"一致） |
| 12/14 adapter fat sim ✅ | CSJ/GDT/KS/Octopus/MSAd/Gromore/JuTui/AdScope/Kuying/BeiZi adapter、KSAdSDK 5.9.10.1、JTAdSDK（聚推底层）、OctopusSDK、KuyingSDK、BUTTSDKFramework(x86_64-sim only) |
| 仅真机 | **WindMillBaiduAdapter、WindMillMTGAdapter**（唯二例外，与 ToBid 官方文档矩阵互证） |
| 纯真机 | BaiduMobAdSDK 10.070 |
| podspec 注入门禁 | GDTMobSDK（EXCLUDED arm64 + 老式切片）、MintegralAdSDK（EXCLUDED arm64） |
| 底层 SDK | GDTMobSDK 4.16.10=arm64_armv7+i386_x86_64-sim（老式）；KSAdSDK fat；MintegralAdSDK 7.7.6 本体 fat |

## 八、T09 广告平台官方模拟器政策调研（原文实抓）

| 平台 | 官方口径（原文要点） | 对模拟器广告请求/投放的态度 |
|---|---|---|
| Taku | "不推荐使用模拟器进行加载广告的，因为广告的填充率变低"；提供 CocoaPods EXCLUDED_ARCHS 配置方案"可以尝试使用模拟器运行" | 不推荐但不禁；无风控/计费条款；无版本范围 |
| ToBid | "部分渠道不支持 如 Sigmob 穿山甲渠道不支持，建议使用真机进行测试" | 仅点名两渠道，不得扩大解释为全渠道 |
| 优量汇 | 错误码 4007："当前广告形态不支持模拟器，或开屏不支持Pad"，官方建议真机 | **按广告形态在请求层拒绝模拟器**（L4/L6 明确受限） |
| 穿山甲 CSJ | 5.1.0.5 (2023-02-17) 起 XCFramework 并支持模拟器 arm64；另有"20001 无合适广告返回→不要使用模拟器测试" | 二进制层支持；请求层按形态/流量表现 |
| ToBid 5.10.2+ | "SDK 产物同时提供真机 arm64 与模拟器 arm64 + x86_64 切片"；"不再替接入方排除模拟器转 arm64" | 官方支持模拟器构建；渠道矩阵明确（百度/Mintegral 等无切片） |
| Sigmob | 测试文档提供官方 iOS 测试 ID（开屏/激励/原生/插屏，竞价+非竞价，不校验包名）；测试设备=IDFA 绑定 | 测试资源齐备；无明确模拟器禁令（但 ToBid FAQ 点名 Sigmob 渠道不支持模拟器） |
| 百度百青藤 | 测试工具=设备 IDFA 绑定的定向模拟填充（真机语境） | 无模拟器支持声明；二进制层无模拟器切片 |
| 快手 KSAdSDK | 无明确模拟器政策文档；二进制层 fat sim 切片（本调研实测） | L4 未实测，标记未验证 |
| Mintegral | 无明确模拟器政策文档；MintegralAdSDK 7.7.6 本体 fat sim 切片（实测）；但 ToBid MTG adapter 仅真机 | 二进制层本体支持、渠道 adapter 不支持（TB 线） |

## 九、六层兼容矩阵汇总（L1–L6）

**L1 编译 / L2 链接（二进制层，实测）**：见 §七。
**L3 运行（实测）**：case_g2（POC 三切片 + AnyThinkiOS 平台核心）arm64-sim 完整运行：+load 注册→Swift 导入→版本 1.2.1→远端配置请求→业务错误 400 优雅回调→14000 安全失败→零崩溃。SDK 骨架在模拟器上运行无异常，未见 Flame 侧模拟器环境检测。
**L4 广告请求 / L5 测试广告 / L6 正式投放**：**本次全部 NOT_RUN（如实标注）**。原因：(a) 全依赖链接被第三方 device-only 项阻塞，无法在模拟器上装载真实广告栈；
 (b) 本次未配置任何官方测试位/Debug Key/测试设备绑定（缺合法测试参数=测试条件阻塞）；(c) L5/L6 需平台后台配置与真机对照，属正式修复阶段工作。禁止将 NO_FILL 判为"模拟器被屏蔽"；禁止将缺切片判为"服务端不允许模拟器投放"。
- 支持模拟器广告测试的候选源（L1/L2 已齐、L4 待验）：CSJ/GroMore、快手、Octopus/ZY、美数 MS、聚推、AdScope、酷盈、BeiZi、FSUnion、AdGain、Funlink、Mintegral 本体
- 无法在模拟器编译链接的源（L1/L2 实测）：百度（两线）、TB-Mintegral（MTG adapter）、TK-GDT adapter、TK-Sigmob adapter
- 官方明确限制模拟器投放：优量汇（4007 按形态拒绝）、Sigmob 渠道（ToBid FAQ 点名）、穿山甲（20001 场景官方建议真机）
- 尚无法判断（未实测）：上述候选源的 L4-L6 实际表现

## 十、技术方案对比与 POC 结果（T06 修订版）

| 方案 | 内容 | POC 结果 | 评估 |
|---|---|---|---|
| A 完整原生模拟器兼容 | Flame 补 arm64-sim 切片（fat 形态 ios-arm64_x86_64-simulator），真机字节不变 | SDK 侧：双线三切片构建 PASS（隔离断言干净、符号集与真机零差异）；客户侧：case_g2 完整闭环 PASS | **必要前提成立**；但 A 单独不足以让含全部广告源的宿主在模拟器构建（§二 E/F） |
| B1 按广告源隔离 | 平台核心+可模拟器源进模拟器构建；无切片源从模拟器链路隔离（聚合门禁清除+依赖裁剪或专用 pod） | case_g2=最小形态 PASS（平台核心+flame 链接运行）；聚合 xcconfig 门禁需清理（POC 用 sed 披露性验证，正式形态待设计） | **可行方向**；正式实施需解决：门禁清除的正规化（podspec user_target_xcconfig 覆盖或宿主 Podfile post_install）、裁剪形态（同 Pod 条件依赖不可行→专用模拟器 pod 或官方未来切片跟进） |
| B2 纯模拟器 Provider | TARGET_OS_SIMULATOR 分离实现 | 未开发（B1 可行故降兜底） | 不预设统一失败；仅在 A+B1 均不可行时再评估 |
| C Rosetta/x86_64 | 旧版临时兼容 | case_b 证实 alpha.4 x86_64-sim 全链 PASS（Baidu 10.050=fat、TK podspec 只依赖 ToBid-iOS-RC Core 子规范）；1.2.1 因 Baidu 10.070 丢切片已断 | 仅对旧版本有效；1.2.1 不可行；非长期方向 |

## 十一、真实根因（证据链闭环）

1. 客户报错类别未确认（无 Build Log），但"找不到头文件"**不是** Flame 产物缺陷（§三）。
2. alpha.4 客户宿主模拟器构建失败机制=第三方 podspec 注入的 EXCLUDED/VALID_ARCHS 门禁（alpha.4 聚合 xcconfig 实测在案）锁死 arm64-sim，x86_64-sim 链路当时可通（case_b PASS）。
3. 1.2.1 TK 模拟器构建失败机制=同型门禁 + BaiduMobAdSDK 10.070 丢模拟器切片回归 + GDT/Sigmob adapter 无 arm64-sim；
4. 1.2.1 TB 同理（WindMillBaiduAdapter/MTG 仅真机）。

## 十二、正式修复建议（交负责人裁决）

**推荐：方案 A + B1 组合（两阶段）**
- 阶段 S1（Flame 侧，可先行）：构建脚本新增 arm64-sim 模拟器归档分支，产物形态改 ios-arm64 + ios-arm64_x86_64-simulator（lipo 合并），真机字节零改动；x86_64-sim 切片字节保留。发布为 1.2.2（或 1.2.1.small？——建议新版本号）。
- 阶段 S2（依赖侧，与 S1 同发或分步）：
  - TK：升级/替换阻塞项——百度渠道（等 AnyThinkBaiduAdapter 或 BaiduMobAdSDK 官方补切片，或按源隔离）、GDT/Sigmob adapter（等 Taku 出 arm64-sim 或按源隔离）、SigmobAd-iOS 门禁（Flame podspec user_target_xcconfig 显式覆盖或文档指引客户 post_install 清理）；
  - TB：WindMillBaiduAdapter/MTG（ToBid 官方已声明无切片——只能按源隔离，等待渠道跟进）；
  - 模拟器构建的可构建范围=平台核心+fat sim 源（case_g2 已证最小形态）。

## 十三、客户接入方式影响

- 方案 A（同 Pod 名/同 API/同依赖清单）落地后：客户侧仅需改版本号；arm64-sim 链路的可构建性取决于第三方矩阵（§七），Flame 不代客户清除第三方门禁（SigmobAd-iOS 等写进宿主聚合 xcconfig 的门禁，可提供官方指引片段而非静默清除）。
- Git-tag 路径与 specs 路径 spec 定义零差异（已 diff 实证），通道等价；ghfast.top 代理为传输层变量，本机不可达已如实披露。
- alpha.4 客户临时解法（在升级前）：x86_64 模拟器 + Rosetta（case_b 已证 alpha.4 x86_64-sim 全链 PASS）；如客户坚持 arm64-sim，需在宿主 Podfile post_install 清理聚合 EXCLUDED/VALID_ARCHS 并接受 GDT/Sigmob adapter 链接失败（无切片，无法绕过）。

## 十四、真机回归风险（T07）

- 真机切片字节零改动（修复仅新增 sim 切片）→ 双线静态架构/依赖矩阵/13 公共头/API 合同/收益收敛成果/初始化~原生全链真机行为零变化。
- App Store IPA：sim 切片由 ASC 薄化剥离，真机 IPA 体积与合规零影响；开发期 .xcframework 磁盘 +~1.3MB/线。
- 残余风险：arm64-sim 切片 minos=14.0（不改真机契约）；设备切片重建字节差异仅存在于"重建法"，推荐"新增切片法"（保留发布字节）避免。

## 十五、后续开发计划（建议，交负责人裁决）

| 阶段 | 内容 | 验收标准 |
|---|---|---|
| SIM-S1（SDK 侧） | 构建脚本加 arm64-sim 分支 + 产物三切片形态（fat-sim）+ 符号/隔离断言 | 双线产物三切片全绿；真机字节不变；断言脚本进发布前置检查 |
| SIM-S2（门禁正规化） | Flame podspec user_target_xcconfig 清理第三方门禁的方案定型（覆盖验证）或官方接入文档指引 + B1 裁剪形态定型 | 宿主无需手工 sed；B1 形态宿主 arm64-sim 全链构建通过 |
| SIM-S3（L4-L6 实测） | 配置官方测试位（Flame 测试 App/官方测试 ID/Debug Key），模拟器真实广告请求 L4-L6 验证 | 分源六层矩阵 L4-L6 填实；区分编译链接/运行/请求/测试/投放五类事实 |
| SIM-S4（发布） | 按 §十六 门禁发布新版本 + 客户升级指引 | 正式渠道消费验证全绿 |

## 十六、发布门禁建议（T08）

- 必测门禁：分发产物消费验证（Podfile+Podfile.lock 归档）/ xcframework 切片清单断言（ios-arm64 + ios-arm64_x86_64-simulator）/ 归档 object 平台标记 / 双切片头文件一致 / ObjC+Swift 导入 / arm64-sim 编译+链接+启动 / 安全初始化+广告调用安全失败 / 零虚假广告事件 / 真机 Release 回归 / 依赖隔离断言 / 公开 API 收敛 / 包体积回归。
- x86_64-sim：建议降级为信息项（best-effort）——Rosetta 实测可用但 Apple 已宣布淘汰路线；切片字节保留；强制与否交负责人裁决。

## 十七、未解决问题与待裁决事项

1. 客户首错类别未确认（需客户 Build Log）；客户环境（Xcode 版本/芯片/是否 Rosetta）未知。
2. Flame podspec user_target_xcconfig 能否可靠清除第三方 EXCLUDED/VALID_ARCHS 门禁（聚合合并顺序依赖 CocoaPods 实现细节）——SIM-S2 POC 验证。
3. L4-L6 真实广告请求/测试/投放实测（需测试位配置+负责人授权）。
4. x86_64-sim 门禁去留（§十六）。
5. 百度渠道补切片时间表（官方无 ETA）、GDT/Sigmob Taku adapter arm64-sim 跟进（无 ETA）。

## 十八、Q1–Q10 逐问结论（结论分级：已证实/已复现/POC 验证/推测/未验证/环境阻塞/第三方阻塞）

| Q | 答案 | 分级 |
|---|---|---|
| Q1 客户旧版根因 | alpha.4 宿主模拟器构建失败机制=第三方 podspec 注入的 EXCLUDED/VALID_ARCHS 门禁锁死 arm64-sim + （若走 x86_64）第三方历史切片当时可用。客户首错类别未确认（无 Build Log） | 门禁部分=已复现；客户首错=未确认 |
| Q2 1.2.1 同问题？ | 是，同型且更重：门禁依旧 + Baidu 10.070 丢切片回归 + GDT/Sigmob adapter 无 arm64-sim | 已复现 |
| Q3 Flame 缺 arm64-sim 原因 | xcFramework_build.sh 显式 ARCHS="x86_64"；源码零架构条件编译；历史依据已过时 | 已证实 |
| Q4 阻塞依赖清单 | TK：BaiduMobAdSDK 10.070（无 sim 二进制）、AnyThinkMediationGDTAdapter/SigmobAdapter（无 arm64-sim）、SigmobAd-iOS 5.1.3（podspec 门禁）；TB：WindMillBaiduAdapter/WindMillMTGAdapter（仅真机）、GDTMobSDK/MintegralAdSDK（podspec 门禁） | 已证实 |
| Q5 同 Podfile+API 修复？ | Flame 本体可（同 Pod 名/同 API/三切片 POC 已验）；广告源全链模拟器构建仍受第三方矩阵限制（§七） | Flame 层=POC 验证；全链=第三方阻塞 |
| Q6 需要模拟器专用实现？ | 不需要（B1 最小形态已证可行；不预设统一失败） | POC 验证 |
| Q7 如何隔离不兼容依赖 | B1：平台核心+可构建源进模拟器链路；无切片源隔离（podspec 门禁覆盖/专用 pod/等官方切片）；POC 用 sed 披露性验证聚合门禁可清除 | POC 验证（机制层）；正式化待 SIM-S2 |
| Q8 真机保障 | 真机字节零改动+发布门禁（§十六）重验真机 Release 回归 | 设计完成 |
| Q9 推荐方案 | A+B1 组合（两阶段），依据=全部 POC 实证 | POC 验证 |
| Q10 阶段划分 | SIM-S1~S4（§十五），每阶段验收标准见表 | 建议（待裁决） |

## 十九、证据归档

- 证据目录：~/zcode-work/evidence/flame_ios_sdk-fe4b947b/20261217-ios-sim-s0/（T03_xcfw_audit/、T02_build_logs/、T06_poc/、T05/T09 汇总、WORKING_NOTES.md 全链工作笔记）
- POC xcframework：T06_poc/poc_xcfw_tk、poc_xcfw_tb（ios-arm64 + ios-arm64_x86_64-simulator 双切片）
- 隔离调研空间：~/zcode-work/scratch/flame_ios_sdk-fe4b947b/20261217-ios-sim-s0/（dist_repo 克隆、case_a~g2 消费者工程、t06_sdk_src POC 源码工作区），manifest 已登记
- 零 push/零 commit/零 Tag 改动/零生产代码改动；本报告为开发仓 docs 新增文件（未提交，留负责人审阅）

## 二十、S0→S1 承接修订记录（2026-12-17，负责人有条件验收后收敛口径）

本节为 S1 启动时的结论澄清，不改动上文历史结论的形成过程：

1. **Flame 自身兼容性缺口成立**：缺失 arm64 simulator 切片是 Flame 产物自身缺口（xcFramework_build.sh 显式 ARCHS=x86_64 所致），该缺口与"客户首错由第三方门禁引发"是两个独立事实，均成立。
2. **头文件完整≠客户报错确认**：现有切片头文件完备仅证明产物无此缺陷，不等于客户具体"找不到头文件"报错已被定位。
3. **客户原始 Build Log 尚未取得**，客户首错类别维持"未确认"。
4. **case_g2 的证明范围有限**：仅证明"TK 线最小依赖组合（POC 三切片 flame + OpenSSL + AnyThinkiOS 平台核心）可在 arm64 模拟器构建、启动、安全调用"；不证明全依赖宿主可构建。
5. **同一 Pod 自动隔离真机/模拟器依赖的机制尚未验证**（podspec 条件链路径与门禁合并顺序待 SIM-S1 spike 实测）。
6. **真机零影响是 SIM-S1 的验收目标**，S0 的 POC 重建真机切片未做发布级字节保护验证。
7. 符号数量口径已统一修正（TK 508/508、TB 440/440）。
8. **验收口径变更（覆盖扩展要求）**：模拟器广告加载与展示不再作为验收要求；模拟器验收=编译/链接/启动/调用/不闪退/不阻塞/广告不可用时安全返回。
