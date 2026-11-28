# 40 · IOS-NATIVE-S0：Taku iOS 原生自渲染广告接入专项调研报告

> 任务：IOS-NATIVE-S0（仅调研，不进入功能开发）
> 调研日期：2026-11-28　|　专项分支：`feature/ios-taku-native-self-render`　|　派生基线：`release/ios-dual-line` @ `bf29abc5d4a28a197245ba8a95ddfb299cfe50cd`
> 证据目录：`docs/knowledge/flame_sdk_ios/evidence/ios-native-s0/`（本报告所有"证据文件"引用均指该目录）
> 口径约束：未执行的构建/真机验证一律标 `NOT_RUN` / `ESTIMATE` / `待核验`，不以估算冒充实测。

---

## 0. 结论速览

| 项 | 结论 |
|---|---|
| 总体结论 | **PASS_WITH_DISCLOSURE**（调研完成；披露项见 §23） |
| Taku SDK | AnyThinkiOS **6.5.84**（二进制版本串 `UA_6.5.84`；Pods 内二进制与 CocoaPods 缓存 `6.5.84-e8fc1` SHA-256 一致） |
| 是否已含 Native Self-Render 能力 | **是**。Core 已含完整 `ATNativeAdOffer / ATNativeADView / ATNativePrepareInfo / rendererWithConfiguration:` 自渲染 API；11 个 Taku 官方 Adapter 二进制均含 `*NativeAdapter` 类 |
| Flame 现状 | `FlameNativeAd` 已走 Taku 自渲染 API，但视图由 SDK 内置固定样式 `AtNativeSelfRenderView` 完成——**宿主拿不到素材、无法绑定自己的 UI**。即"SDK 内置自渲染 = IMPLEMENTED，宿主自渲染 = NOT_IMPLEMENTED" |
| 是否需要新增第三方依赖 | **否**。零新增 Adapter、零新增网络 SDK、零新增图片库（Taku 自带公开 `ATImageLoader`） |
| 是否需要升级 Taku SDK | **否**。6.5.84 已具备全部所需 API |
| 推荐方案 | **方案 C 的最小实现**：同一条 Offer/生命周期/事件管线，保留现有默认渲染入口（`showInContainer:` 行为不变），新增宿主绑定入口（素材模型 + 插槽绑定）。不引入渲染抽象层 |
| 对外 API 影响 | 纯增量：新增 4 个公共头（素材 / 插槽 / 收益信息 三个值对象 + 自渲染协议）、`FlameSdk` 新增 2 个类方法（工厂、能力查询）、`FlameNativeListener` 追加 `@optional` 回调；既有协议 `FlameNativeAd` 零修改 |
| TB 影响 | 适配器逻辑零修改；仅 `FlameTBProvider` 增加 1 个工厂方法，新能力在 TB 线明确返回 `14003`（沿用 Phase 5A.17B 既有降级先例） |
| 包体 | 不新增依赖；仅 Flame 胶水增长，**ESTIMATE** 静态归档约 +130~190 KB（依据见 §18）；宿主 IPA 实际增量 `NOT_RUN`，待 S5 实测 |

**一句话**：不需要任何依赖或 SDK 变更即可接入；工作量全部在 Flame 胶水层（TK 适配器 + 公共素材/插槽模型 + 生命周期治理）。

---

## 1. Git 分支创建及隔离情况

### 1.1 创建前只读检查（证据：`phase0-git-state.txt`）

| 检查项 | 结果 |
|---|---|
| 仓库身份 | `git rev-parse --show-toplevel` = `/Users/khj/Documents/code/97_ad/ios/flame_ios_sdk`（realpath 一致） |
| 创建前分支 / HEAD | `release/ios-dual-line` @ `bf29abc`，`git status --short` 为空（clean） |
| 未提交修改 | 无；`git stash list` 为空 |
| 其他会话 Worktree | 无活跃 Worktree。`git worktree list` 有 5 条历史 `prunable` 记录（`/private/tmp/flame_ios_lingye_release_build`、`p0gta_clean`、`p0h_release`、`p102_audit`、`p1_102_clean`，均 detached HEAD），对应目录已不存在。**按规范未 prune、未清理**，仅在此披露 |
| 专项分支是否已存在 | 本地、`origin`、`distribution` 均不存在；全仓 ref 中无任何含 `native` 的分支 |
| 正式基线三方一致性 | 本地 = `origin`(gitee) = `distribution`(github) = `bf29abc`；`git fetch origin` 后 ahead/behind = `0 / 0` |
| 未合并的 Taku SDK 升级工作 | SDK 升级本体已在基线内（`ca92b79` 是基线祖先）。`upgrade/ios-taku-6.5.84` 本地另有 **3 个未推送的 docs-only 提交**（`5d52178` / `09f37bd` / `81ccaa8`，doc34/35/36，235 行纯文档）不在基线——与本专项无关，未触碰 |
| 其他进行中的 iOS 专项 | `release/ios-1.1.1-small.1`（2 提交，精简维护线，按既定口径不与主线合并）；`test/ios-five-sources-size` 与基线同指针（I2 已 CLOSED）。均与本专项无交集 |

### 1.2 创建结果

```text
正式基线分支：            release/ios-dual-line
正式基线 commit：         bf29abc5d4a28a197245ba8a95ddfb299cfe50cd
专项工作分支：            feature/ios-taku-native-self-render
专项分支 HEAD（创建时）： bf29abc5d4a28a197245ba8a95ddfb299cfe50cd（= 基线）
远端专项分支：            origin/feature/ios-taku-native-self-render（gitee，已 push，upstream 已建立）
实际工作目录：            /Users/khj/Documents/code/97_ad/ios/flame_ios_sdk（主检出）
是否使用独立 Worktree：   否（工作区 clean、无其他会话占用，无需隔离）
基线同步方式：            git merge --ff-only origin/release/ios-dual-line → "Already up to date"（无操作）
分支创建时间：            2026-11-28 09:08:10 CST
正式基线是否含本专项改动：否
```

执行动作：`git fetch origin` → `git merge --ff-only origin/release/ios-dual-line`（无操作）→ `git switch -c feature/ios-taku-native-self-render` → `git push -u origin feature/ios-taku-native-self-render`。未执行 reset / rebase / force / tag 操作。

---

## 2. 当前 iOS 工程架构

### 2.1 工程基本情况

| 项 | 实际情况 | 证据 |
|---|---|---|
| 语言 | 纯 Objective-C（`flame_sdk_ios/` 下 83 个跟踪文件 = 81 个 `.m/.h` + 2 个 README，无 Swift 源；`swift_version = '5.0'` 仅为 podspec 消费侧声明） | `git ls-files flame_sdk_ios`；`flame_sdk_ios.podspec:46` |
| 工程文件 | `flame_sdk_ios.xcodeproj`（objectVersion 77，使用 `PBXFileSystemSynchronizedRootGroup`）+ `flame_sdk_ios.xcworkspace`（含 Pods） | `project.pbxproj:6, 60` |
| Target | 2 个：`flame_sdk_ios`（`com.apple.product-type.framework`）、`flame_sdk_iosTests`（单元测试 bundle） | `project.pbxproj:150-197` |
| Scheme | 无 shared scheme（`xcshareddata/xcschemes` 不存在），构建由脚本以 `-scheme flame_sdk_ios` 驱动 | `xcFramework_build.sh:147` |
| Deployment Target | **产品契约 13.0**：Podfile `platform :ios, '13.0'`、双 podspec `deployment_target = '13.0'`、构建脚本命令行 `IPHONEOS_DEPLOYMENT_TARGET="13.0"`。工程文件内残留 `15.6`（framework target）/`18.5`（project 级）为本地开发值，被脚本覆盖；已发布 TK 归档 28 个目标文件实测全部 `minos 13.0` | `Podfile:30`；`flame_sdk_ios.podspec:45`；`xcFramework_build.sh:151,166`；`project.pbxproj:357,391,462,521`；`artifact-size-baseline.txt` §A |
| 构建配置 | Debug / Release；`CODE_SIGNING_ALLOWED = NO`、`DEFINES_MODULE = YES`、`SKIP_INSTALL = YES`、`MARKETING_VERSION = 1.1.1` | `project.pbxproj:344,363,378,397` |
| 单元测试 | `flame_sdk_iosTests.m` 仅模板用例（`testExample` / `testPerformanceExample`），**无任何广告逻辑测试** | `flame_sdk_iosTests/flame_sdk_iosTests.m:24-34` |
| Demo 工程 | 不在本仓。宿主示例 = 同级独立仓 `adsurge-ios-demo`（Swift/SwiftUI）；另有客户交付包 `docs/customer-delivery/native-video-feed-ios/`（在 Demo 仓） | `adsurge-ios-demo/Sources/Ad/NativeAdManager.swift` |
| 构建工具链 | Xcode 26.0.1（归档 `sdk 26.0`）+ CocoaPods 1.16.2 | `artifact-size-baseline.txt` §A；`Podfile.lock` |

### 2.2 实际架构图

```mermaid
flowchart TB
    subgraph HOST["宿主 App（adsurge-ios-demo / 客户 App）"]
        H["FlameSdk.create*Ad(...) + 实现各 Flame*Listener"]
    end
    subgraph PUBLIC["公开层：10 个公共头（TK / TB 两线同一份）"]
        S["FlameSdk（工厂 + 初始化状态机）"]
        I["FlameSplashAdImpl / FlameRewardAdImpl / FlameInterstitialAdImpl / FlameBannerAdImpl / FlameNativeAdImpl"]
        M["FlameCallback / FlameBannerAdMaterial / FlameBannerAdRenderSlots"]
    end
    subgraph CORE["内部公共层：两线都编译，不 import AnyThink / WindMill"]
        C["FlameConfigManager / FlameAppEntity / FlameConfigLocalStorage"]
        R["FlameMediationRegistry / FlameMediationRouter"]
        P["FlameMediationProvider 协议 / Flame*AdapterProtocol 协议"]
        U["FlameLogger / FlameNetworkUtils / FlameAesCryptoUtils / FlameMd5SignatureUtils"]
    end
    subgraph TK["TK 胶水：TB 构建按 At*.* / FlameTKProvider.* 整文件排除"]
        TKP["FlameTKProvider（+load 注册 tk）"]
        ATA["AtReward / AtSplash / AtInterstitial / AtBanner / AtNative Adapter"]
        ATB["AtNativeSelfRenderView（SDK 内置自渲染视图）"]
    end
    subgraph TB["TB 胶水：TK 构建按 Tb*.* / FlameTBProvider.* 整文件排除"]
        TBP["FlameTBProvider（+load 注册 tb）"]
        TBA["TbReward / TbSplash / TbInterstitial / TbBanner / TbNative Adapter"]
        TBB["TbNativeSelfRenderView（SDK 内置自渲染视图）"]
    end
    EXT1["AnyThinkiOS 6.5.84（动态 framework，podspec 依赖）+ 11 Adapter"]
    EXT2["ToBid-iOS 5.10.3（静态归档，podspec 依赖）"]
    H --> PUBLIC --> CORE
    CORE --> TK --> EXT1
    CORE --> TB --> EXT2
```

### 2.3 代码归属划分

| 归类 | 内容 | 关键路径 |
|---|---|---|
| TK 专有实现 | `FlameTKProvider`、5 个 `At*Adapter`、`AtNativeSelfRenderView` | `flame_sdk_ios/mediation/tk/`、`flame_sdk_ios/adapter/tk/` |
| TB 专有实现 | `FlameTBProvider`、5 个 `Tb*Adapter`、`TbNativeSelfRenderView` | `flame_sdk_ios/mediation/tb/`、`flame_sdk_ios/adapter/tb/` |
| 双线公共基础设施 | `core/`（Sdk、ConfigManager、AppEntity、Callback、ErrorCode、Logger）、`mediation/`（Registry、Router、Provider 协议、5 个 Adapter 协议）、`utils/`、`ads/*Impl` | `flame_sdk_ios/core/`、`flame_sdk_ios/mediation/`、`flame_sdk_ios/utils/`、`flame_sdk_ios/ads/` |
| 对外公开 API | 10 个公共头 | `flame_sdk_ios/flame_sdk_ios.h:17-24`；`project.pbxproj:43-54`（publicHeaders） |
| Demo / 测试代码 | Demo 在独立仓；本仓仅模板单测 | `flame_sdk_iosTests/` |
| 历史遗留 | `ads/nativate/` 目录名拼写错误（README 已注明"历史目录命名，当前保持兼容"）；`FlameAdapterManager.initSDKWithAppId:` 遗留 TK 入口；`FlameSdk.m` 顶部"单二进制"注释与当前"静态双线"实现并存 | `README.md:41`；`FlameAdapterManager.m:61-109`；`FlameSdk.m:18-35` |

---

## 3. TK / TB 双线隔离机制

| 隔离维度 | 机制 | 证据 |
|---|---|---|
| 编译隔离 | 构建脚本传入 `GCC_PREPROCESSOR_DEFINITIONS=... FLAME_BUILD_TK=1`（或 `FLAME_BUILD_TB=1`），并用 `EXCLUDED_SOURCE_FILE_NAMES` **按文件名整文件排除**：`tk-static` 排除 `Tb*.* FlameTBProvider.*`；`tb-static` 排除 `At*.* FlameTKProvider.*` | `xcFramework_build.sh:98-121, 155-156, 170-171` |
| 源码级宏 | 仅 2 个公共文件使用宏：`FlameSdk.m`（`:36-41, 365-378`）与 `FlameAdapterManager.m`（`:29-31, 72-108`）。Adapter 文件本身不写宏，靠文件名排除（文件头注释里的"宏隔离"是历史措辞） | 源码检索 |
| 依赖隔离 | TK podspec 依赖 `AnyThinkiOS`；TB podspec 依赖 `ToBid-iOS`；两者互斥不可同时接入 | `flame_sdk_ios.podspec:59`；`flame_sdk_ios_tb.podspec:67-86` |
| 运行期平台选择 | 服务端下发 `pt`（tk/tb）→ `FlameMediationRegistry` 查 Provider → `FlameMediationRouter` 激活 → 仅被激活 Provider 执行平台初始化 | `FlameSdk.m:136-180` |
| 产物隔离 | 两份互斥静态归档：根目录 `flame_sdk_ios.xcframework`（TK）、`tb/flame_sdk_ios.xcframework`（TB）；module 名均为 `flame_sdk_ios` | `xcFramework_build.sh:183-185, 269-278` |
| 构建期断言 | ① 必须是 `current ar archive`；② Flame core 符号齐全；③ 本线胶水符号齐全（`EXPECT_GLUE_SYMBOLS`）；④ **对侧符号（定义+未定义）必须为 0**（`OTHER_LINE_SYMBOLS`）；⑤ module.modulemap 存在。任一失败即中止 | `xcFramework_build.sh:202-262` |
| 平台选择机制 | 同"运行期平台选择"；Provider 由 `+load` 自动注册，依赖 podspec 的 `-ObjC` | `FlameTKProvider.m:30-36`；`flame_sdk_ios.podspec:97-103` |
| 打包发布 | `./xcFramework_build.sh tk-static` / `tb-static` → 静态归档（真机 arm64 + 模拟器 x86_64）→ 拷贝到仓内 → 提交 → 同仓同 tag 分发（根=TK、`tb/`=TB）+ flame-specs 双 spec | `xcFramework_build.sh:72-90`；`flame_sdk_ios.podspec:38` |

**对本专项的直接约束（关键）**：

1. **新增 TK 专有类必须以 `At` 前缀命名**，才会被 TB 构建的排除模式 `At*.*` 自动排除；否则 TB 归档会混入 AT* 引用，被断言 ④ 拦截或导致 TB 客户链接失败。
2. **公共层代码（两线都编译）不得 import AnyThink**，只能通过协议与 TK 专有类交互。
3. 新增类应同步补进 `xcFramework_build.sh` 的 `EXPECT_GLUE_SYMBOLS`（TK）与 `OTHER_LINE_SYMBOLS`（TB 断言），保持断言覆盖。
4. 新增公共头需登记到 `project.pbxproj` 的 `publicHeaders` 列表（`PBXFileSystemSynchronizedBuildFileExceptionSet`）并在伞头 `flame_sdk_ios.h` 增加 import。**注意伞头当前并未直接 import `FlameNativeAd.h`**（仅经 `FlameSdk.h:16` 传递引入）。

---

## 4. 当前 Taku SDK 版本与集成方式

| 调查项 | 实际情况 | 证据 |
|---|---|---|
| Taku SDK 当前版本 | **AnyThinkiOS 6.5.84**（Core `AnyThinkiOS/AnyThinkSDK`） | `Podfile:49`；`flame_sdk_ios.podspec:59`；`Podfile.lock:2-4` |
| 版本证据链（三重） | ① Podfile.lock / Manifest.lock = 6.5.84；② 二进制内版本串 `UA_6.5.84`（唯一匹配）；③ 仓内 Pods 二进制 SHA-256 `924af3dc…` 与 CocoaPods 缓存 `AnyThinkiOS/6.5.84-e8fc1` **逐字节一致**。framework `Info.plist` 的 `CFBundleShortVersionString` 为 `1.0`，不能作为版本依据 | `sdk-6.5.84-native-headers.txt` |
| 集成方式 | CocoaPods。构建期：Podfile 声明 `pod 'AnyThinkiOS','6.5.84'` 仅供编译头文件；分发期：podspec `s.dependency 'AnyThinkiOS', '6.5.84'` 由客户 App 解析 | `Podfile:49`；`flame_sdk_ios.podspec:59` |
| SDK 模块名称 | pod `AnyThinkiOS` → subspec `AnyThinkSDK` → `AnyThinkSDK.xcframework`（`ios-arm64` + `ios-arm64_x86_64-simulator`）→ 动态 framework `AnyThinkSDK.framework`（arm64 Mach-O dylib，3,777,624 B） | `Podfile.lock:2-4`；`artifact-size-baseline.txt` §C |
| AnyThink 历史命名使用情况 | 类前缀 `AT*`（`ATAPI`/`ATAdManager`/`ATNative*`），umbrella 为 `<AnyThinkSDK/AnyThinkSDK.h>`（131 个 import）。**6.5.84 已无 `AnyThinkNative/AnyThinkNative.h`**——仓内旧文档 `doc/tk_doc/塔库原生广告对接说明.md:15` 仍写 `#import <AnyThinkNative/AnyThinkNative.h>`，属过期写法。代码注释/日志中混用 "TopOn" | `sdk-6.5.84-native-headers.txt`；`AtNativeAdapter.h:10` |
| Native 相关模块是否已存在 | **已存在且完整**：`ATAdManager+Native.h`、`ATNativeAdOffer.h`、`ATNativeADView.h`、`ATNativeADConfiguration.h`、`ATNativePrepareInfo.h`、`ATNativeADDelegate.h`、`ATNativeMaterialProtocol.h` 等，全部由 umbrella 引入 | `AnyThinkSDK.h:59-67, 106-107` |
| SDK 初始化入口 | `FlameSdk +initWithAppId:appKey:callback:` → `FlameConfigManager updateAppWithAppId:` 拉取配置 → `UpdateAppCallback.success` → Router 激活 Provider → `FlameTKProvider initializeWithAppId:appKey:callback:` → `[ATAPI sharedInstance] startWithAppID:appKey:error:` | `FlameSdk.m:403-449, 125-181`；`FlameTKProvider.m:42-96` |
| App ID / App Key 来源 | **聚合平台 AppId/AppKey 由服务端下发**：`POST https://api.adsurge.cn/api/v1/sdk/init` → `data.edata`（AES 解密）→ `FlameAppEntity.aId / aKey`。宿主只提供 Flame 自己的 `appId/appKey` | `FlameConfigManager.m:151-161, 323-326`；`FlameAppEntity.m:31-37` |
| Placement ID 管理机制 | 服务端下发 `pIds` 映射表（Flame 广告位 ID → Taku 广告位 ID）；`getPId:` 查表；配置持久化到本地（网络失败时回退完整缓存） | `FlameConfigManager.m:372-376, 208-231`；`FlameAppEntity.m:40-50` |
| SDK 初始化状态 | `FlameSdk` 四态：Uninitialized / Initializing / Initialized / Failed；Failed 后必须 `+clear` 再重试 | `FlameSdk.m:56-61, 413-440` |
| TK 弱链接守卫 | `initializeWithAppId` 开头 `NSClassFromString(@"ATAPI") == nil` 时回调 `TK_PLATFORM_REQUIRES_ANYTHINK` 失败 | `FlameTKProvider.m:58-65` |
| 隐私授权及 ATT 处理 | **Flame 源码中零 ATT / IDFA / 隐私合规代码**（全量检索无 `NSUserTracking` / `ATTrackingManager` / `setDeniedUploadInfo` 等）。ATT 授权弹窗、`NSUserTrackingUsageDescription`、SKAdNetwork 均由宿主 App 负责。官方要求：ATT 申请须在 `applicationDidBecomeActive` 之后；SDK 初始化须在用户同意隐私政策之后、不得放在启动路径、且须先于 load（初始化幂等）——这三条的落实取决于宿主何时调用 `FlameSdk.initWithAppId`，Flame 自身不强制。AnyThinkSDK 自带 `PrivacyInfo.xcprivacy`（声明 DeviceID/PerformanceData、SystemBootTime/DiskSpace/FileTimestamp/UserDefaults）；**Flame framework 自身无隐私清单**（既有债务）。**官方隐私清单说明未找到** | 源码检索；`AnyThinkSDK.framework/PrivacyInfo.xcprivacy`；doc13:317-320；`official-docs-taku.md` §D.5 |
| **既有合规风险（非本专项引入）** | `FlameTKProvider` 在初始化时**无条件**执行 `[ATAPI setLogEnabled:YES]` 与 `[ATAPI integrationChecking]`（不区分 Debug/Release）。官方明确：`setLogEnabled:` "会输出 IDFA 与设备信息，仅用于集成调试。请用 `#if DEBUG` 包裹，禁止带入 Release 包"；`integrationChecking` 在 Flame 自己的注释里也写着"仅建议在测试阶段使用" | `FlameTKProvider.m:76-78`；`official-docs-taku.md` §D.5；`ATAPI.h:285-286` |
| 与官方最新版本的关系（仅披露，本专项不升级） | 6.5.84 发布于 2026-10-13；6.5.x 线已到 **6.5.92**（2026-11-09），另有 **6.6.x** 线（最高 6.6.20，2026-11-17）。**官方无公开 changelog**，6.5.84 之后的变更内容无从得知。各 Adapter 在 CDN 上也有更新版本，与 6.5.84 的兼容性未核实 | `official-docs-taku.md` §D.6 |
| 当前版本升级历史 | Core 6.5.60 → 6.5.71 → 6.5.84（P2-TK，2026-10-20，doc27）；1.1.1 仅将百度 Adapter 10.061.2.0 → 10.070.2.0（Core 不动，doc37） | `~/Library/Caches/CocoaPods/Pods/Release/AnyThinkiOS/`；doc27 / doc37 |
| 其他未合并的 Taku 升级专项 | SDK 升级本体**已进入正式双线基线**（`ca92b79` 为基线祖先，`1.1.0` tag @ `19903c2`）。`upgrade/ios-taku-6.5.84` 本地领先的 3 个提交为纯文档（doc34/35/36，Native 短剧 Demo 评估），不含 SDK/依赖变更 | §1.1；`phase0-git-state.txt` |

**结论：本专项所有技术判断以基线内的 6.5.84 为准，不假定任何其他分支版本。**

---

## 5. 广告平台及 Adapter 依赖矩阵（TK 线，13 源）

证据分级说明：
- **声明** = `flame_sdk_ios.podspec` 依赖行；**解析** = Adapter podspec 的 `dependencies`；**链接** = Adapter arm64 二进制内 `nm -gU` 可见的 ObjC 类；**运行** = 仓内验收文档的真机日志引用。
- "含 `*NativeAdapter` 类"只证明 Adapter 提供了 Native 适配实现（链接级），**不等于该平台已具备真实投放能力，也不证明返回的是自渲染物料**。逐平台的"自渲染/模板"能力由平台后台代码位类型 + Taku 后台广告源类型配置共同决定，须逐源真机核验（见 §23 待核验项）。

| # | 广告平台 | Network SDK 版本（解析结果） | Adapter 版本 | Adapter 内含广告格式（链接级） | 原生自渲染支持 | 需新增依赖 | 证据 |
|---|---|---|---|---|---|---|---|
| 0 | Taku Core | AnyThinkiOS **6.5.84** | — | 聚合核心（406 个导出类） | **支持**（API 完备，见 §9） | 否 | `podspec:59`；`sdk-6.5.84-native-headers.txt` |
| 1 | 穿山甲（单接） | Ads-CN/BUAdSDK 7.8.0.5 + CSJMediation-Only 7.8.0.5 | AnyThinkMediationTTAdapter_Mix **7.8.0.5.2.1** | 开屏/插屏/Banner/Native/激励视频 | 含 `ATTTNativeAdapter`；自渲染物料待核验 | 否 | `podspec:84`；符号文件 §G |
| 2 | GroMore | Ads-CN/BUAdSDK 7.8.0.5 + CSJMediation-Only 7.8.0.5 | AnyThinkMediationGromoreAdapter **7.8.0.5.2.1** | 五种齐全 | 含 `AlexGromoreNativeAdapter`；**运行：TK Native 真实填充来源**（nfid=46），但该轮返回的是模板物料 | 否 | `podspec:77`；doc30:78, 88 |
| 3 | 腾讯优量汇 GDT | GDTMobSDK 4.16.10 | AnyThinkMediationGDTAdapter **4.16.10.2.0** | 五种齐全 | 含 `ATGDTNativeAdapter`；GDT 需 `kATExtraInfoNativeAdTypeKey` 指定类型（**Flame 当前未传**） | 否 | `podspec:85`；`ATAdManager+Native.h:51` |
| 4 | 百度 | BaiduMobAdSDK 10.070 | AnyThinkMediationBaiduAdapter **10.070.2.0** | 五种齐全 | 含 `ATBaiduNativeAdapter`；待核验 | 否 | `podspec:78` |
| 5 | 快手 | KSAdSDK 5.9.10.1 | AnyThinkMediationKuaiShouAdapter **5.9.10.1.2.0** | 五种齐全 | 含 `ATKSNativeAdapter`；待核验 | 否 | `podspec:83` |
| 6 | 美数 MS | MSMobAdSDKv3 3.0.15.0 | AnyThinkMediationMSAdapter **3.0.15.0.2.0** | 五种齐全 | 含 `ATMSNativeAdapter`；待核验 | 否 | `podspec:79` |
| 7 | ZY（章鱼） | OctopusSDK 2.6.10.7 | AnyThinkMediationZYAdapter **2.6.10.7.2.0** | 五种齐全 | 含 `ATZYNativeAdapter`；待核验 | 否 | `podspec:80` |
| 8 | Funlink（泛连） | FunlinkSDK 2.9.0.3.3 | AnyThinkMediationFunlinkAdapter **2.9.0.3.3.2.0** | 五种齐全 | 含 `ATFunlinkNativeAdapter`；待核验 | 否 | `podspec:81` |
| 9 | 倍子 BeiZi | BeiZiSDK-iOS 5.5.6.0 | AnyThinkMediationBeiZiAdapter **5.5.6.0.2.0** | 开屏/插屏/Native/激励视频（无 Banner） | 含 `ATBeiZiNativeAdapter`；待核验 | 否 | `podspec:82` |
| 10 | Sigmob | SigmobAd-iOS 5.1.3 | AnyThinkMediationSigmobAdapter **5.1.3.2.0** | 开屏/插屏/Native/激励视频（无 Banner） | 含 `ATSigmobNativeAdapter`；待核验 | 否 | `podspec:69` |
| 11 | Taku ADX（酷盈） | SmartdigimktCNSDK 6.5.90 | AnyThinkMediationAdxSmartdigimktCNAdapter **6.5.90.2.1** | 五种齐全（ADX/DirectOffer/MyOffer 三套） | 含 `ATADXNativeAdapter` 等；运行：BID_RESPONSE_PASS（未证明成为 winning） | 否 | `podspec:76`；doc30:89 |
| 12 | AdGain | AdGainSDK 4.2.7.1 | AdGainSDKTakuAdapter **4.2.7.1**（**源码形态**） | 开屏/插屏/Native/激励视频 | `AdGainTakuNativeDelegate.m` 明确区分：自渲染分支 `nativeAdRenderType = ATNativeAdRenderSelfRender`、模板分支 `ATNativeAdRenderExpress` → **源码级支持双类型** | 否 | `podspec:88-89`；符号文件 §G |
| 13 | FSUnion（飞梭） | FSUnionAdSDK 1.0.8.0 | 无独立 Adapter pod | SDK 自身：`FSNativeAd` / `FSNativeAdsManager` / `FSNativeExpressFeedsAd` | **UNKNOWN**：二进制内未发现任何 Taku Adapter 类（仅见对 `ATTrackingManager` 的引用），Taku 侧接入方式无法从产物证实 | 否（本就不新增） | `podspec:90`；符号文件 §G/§H |

补充事实：
- 全部 13 源所需版本均已在本机 CocoaPods 缓存中（离线可复核）。
- AdGain / FSUnion 属"单独集成、非 Taku 下载中心范围"（`KEEP_CURRENT_OUT_OF_TAKU_SCOPE`，doc25:211），本专项不动。
- 对 Adapter 二进制做字符串扫描（符号文件 §H）**不具备区分度**：`nativeAdRenderType`/`isExpressAd` 相关选择器串在全部 Adapter 中均为 0，不能据此判断自渲染/模板能力。
- **官方没有"iOS 各平台 Native 自渲染/模板支持矩阵"**。官方《广告类型对应关系》只给出"平台广告类型 → Taku 广告类型"的后台映射：穿山甲（信息流 / Draw信息流）、优量汇（信息流 / 详情页插入 / 视频贴片 / 沉浸式视频流）、快手（Draw视频 / 信息流）、百度（智能优选模板 / 返回元素 / 竖版视频，iOS≥5.7.90）、Sigmob（原生，iOS≥5.7.80）、泛连（Native，Taku ≥6.5.52）均映射到"原生"；**Taku ADX / 美数 / 章鱼 / 倍孜 / GroMore / AdGain / FSUnion 不在该页**。Taku 后台对部分平台提供按广告位选择"原生类型"的配置：快手"Taku 后台原生广告位选择：信息流-自渲染"（自渲染直播广告，Taku ≥6.2.95）；Taku ADX"原生类型可选'模板'和'自渲染'"。→ "是否回自渲染物料"首先取决于 **Taku 后台该广告位的原生类型配置**，这为 §16.3"为宿主自渲染单独配置广告位"提供了官方依据（`official-docs-taku.md` §D.7）。

### 5.1 七个重点问题的回答

| # | 问题 | 回答 | 依据 |
|---|---|---|---|
| 1 | 当前 Taku SDK 是否已含 Native Self-Render 能力 | **是** | §9 API 矩阵；`AnyThinkSDK.h:59-67` |
| 2 | 现有 Adapter 是否已支持原生自渲染 | 11 个官方 Adapter 均含 Native 适配类，AdGain 源码明确支持自渲染；**但"是否返回自渲染物料"取决于后台配置，须逐源核验** | §5 |
| 3 | 是否存在缺失的 Native 模块 | **否** | Core umbrella 已含全部 Native 头 |
| 4 | 是否需要增加独立广告平台 SDK | **否** | 同上 |
| 5 | 是否必须升级 Taku SDK | **否**。6.5.84 已具备 `ATNativeAdRenderType`、`getNativeValidAdsForPlacementID:`、`destroyNative` 等全部所需 API | §9 |
| 6 | 能否在零新增第三方依赖前提下完成接入 | **能**。图片加载可复用 Taku 公开 `ATImageLoader`（`ATImageLoader.h:15-68`），无需引入 SDWebImage/Kingfisher 等 | `ATImageLoader.h` |
| 7 | 不同广告平台是否存在特殊渲染约束 | 存在（见 §17.4 合规矩阵）；官方明确"第三方后台的类型选择需要和 Taku 后台一致，否则会导致错误"；穿山甲有硬性素材要求（标题或描述 + 至少一张图 + AdLogo）；官方合规指南要求自渲染广告必须一键关闭、必须有广告字样与广告来源标识 | 官方文档 JDKIwh §1；《自渲染广告注意事项》；《隐私合规指南》（`official-docs-taku.md` §B / §D.5） |

---

## 6. 当前广告类型能力矩阵

状态口径：`IMPLEMENTED` = 已实现且有运行证据；`IMPLEMENTED*` = 已实现但运行证据薄弱或待补；`PARTIAL` = 部分实现；`DECLARED_ONLY` = 仅声明；`NOT_IMPLEMENTED` = 未实现；`UNKNOWN` = 无法确认。

| 广告类型 | TK 实现状态 | TB 实现状态 | 对外接口 | 内部实现 | 证据 |
|---|---|---|---|---|---|
| 开屏广告 | IMPLEMENTED | IMPLEMENTED | `+createSplashAdWithViewController:placementId:listener:` / `-show:(UIWindow*)` | `AtSplashAdapter.m`（207 行）/ `TbSplashAdapter.m`（289 行） | `FlameSdk.m:598-654`；doc38（双线开屏 PASS） |
| 插屏广告 | IMPLEMENTED | IMPLEMENTED | `+createInterstitialAdWithViewController:placementId:listener:` / `-show` | `AtInterstitialAdapter.m` / `TbInterstitialAdapter.m` | `FlameSdk.m:540-596`；doc31 / doc38 |
| 激励视频 | IMPLEMENTED | IMPLEMENTED | `+createRewardAdWithViewController:placementId:listener:` / `-show` | `AtRewardAdapter.m` / `TbRewardAdapter.m` | `FlameSdk.m:473-532`；doc38（双线 transId） |
| Banner（Express 模板） | IMPLEMENTED | IMPLEMENTED | `+createBannerAdWithPlacementId:listener:` / `-retrieveAdView` | `AtBannerAdapter.m:110-136` / `TbBannerAdapter.m` | `FlameSdk.m:661-719`；doc31 |
| Banner（SelfRender 宿主自渲染） | IMPLEMENTED | **NOT_IMPLEMENTED**（明确降级：回调 `14003`，不发请求） | `+createSelfRenderBannerAdWithPlacementId:listener:` / `retrieveMaterials` / `bindMaterialAtIndex:slots:` | `AtBannerAdapter.m:237-345`；`TbBannerAdapter.m:55-82, 159-191` | `FlameSdk.m:726-779`；doc30:75（TK PASS） |
| 原生模板广告（Native Express） | IMPLEMENTED | IMPLEMENTED | `+createNativeAdWithViewController:placementId:listener:` / `-showInContainer:` | `AtNativeAdapter.m:249-250, 295-307`；`TbNativeAdapter.m:223-228` | `FlameSdk.m:786-842`；doc30:78（TK/GroMore）、doc30:128（TB/CSJ） |
| 原生自渲染 · SDK 内置样式 | IMPLEMENTED* | IMPLEMENTED* | 同上（`setRenderType:` 仅为非绑定偏好） | `AtNativeAdapter.m:252-282` + `AtNativeSelfRenderView.m`；`TbNativeAdapter.m:229-292` + `TbNativeSelfRenderView.m` | 代码：`AtNativeAdapter.m` / `TbNativeAdapter.m`；运行：doc38:93（TB「Sigmob 自渲染展示」）；**基线内文档缺 TK 非模板物料 Native 的逐行日志引用**（TK 的 Native 真机记录均为模板物料） |
| **原生自渲染 · 宿主自定义 UI（素材 + 绑定）** | **NOT_IMPLEMENTED** | **NOT_IMPLEMENTED** | 无（`FlameNativeAd` 协议仅 `load / isReady / showInContainer: / setRenderType: / remove / destroy`） | 无：`AtNativeAdapter` 在 `showInContainer:` 内部自建 `AtNativeSelfRenderView`，素材不外露 | `FlameNativeAd.h:47-103`；`AtNativeAdapter.m:94-338` |
| 其他广告类型 | 无（无 NativeMix 插屏/激励、无视频流广告等） | 无 | — | — | `FlameSdk.h:71-125` |

> 关于 TB 运行证据的一处文档瑕疵：doc39:94 将 TB Native 冒烟证据写作日志串 "Self-render material bound successfully"，但该字符串**只存在于 TK 的 `AtBannerAdapter.m:183`**，TB 源码中并无。该行不能作为 TB Native 自渲染的证据；TB Native 自渲染的运行证据以 doc38:93 为准，且缺逐行日志引用。此项按"证据薄弱"处理，S4 回归时一并补齐。

### 6.1 现有"SelfRender"的真实语义（重要澄清）

| 名称 | 实际含义 |
|---|---|
| `FlameNativeRenderTypeSelfRender`（=1） | **"由 SDK 走 Taku 自渲染 API 并用内置固定样式展示"**。宿主只传容器，看不到素材，不能改 UI。`AtNativeSelfRenderView` 是 Flame 自己写的 207 行固定布局（icon 50×50、标题 16pt、描述 14pt 两行、CTA 44pt、媒体区固定 16:9） |
| `FlameNativeRenderTypeExpress`（=2） | 由 Taku 返回模板视图 |
| `setRenderType:` | **非绑定偏好**。请求阶段完全不使用，展示阶段按物料 `isExpressAd` / `nativeAdRenderType` 自动分支，不一致只打 warning |

因此 README 中"原生广告（SelfRender）✅"（`README.md:175`）与"宿主自渲染"不是一回事。本专项要新增的是后者。

---

## 7. 现有广告全链路

### 7.1 调用路径（TK Native，现状）

```text
宿主 App
  → FlameSdk +createNativeAdWithViewController:placementId:listener:      [FlameSdk.m:786]
      → isInitialized 守卫（未初始化：同步 onAdError(14000) + 返回 nil）     [FlameSdk.m:790-796]
      → getPId 映射 Flame广告位 → Taku广告位（无映射：14004 + nil）          [FlameSdk.m:799-814]
      → FlameMediationRouter.currentProvider（无：14003 + nil）            [FlameSdk.m:817-826]
      → provider createNativeAdapter… → AtNativeAdapter                   [FlameTKProvider.m:147-154]
      → 包成 FlameNativeAdImpl                                             [FlameSdk.m:841]
  → loadWithWidth:height:                                                 [FlameNativeAdImpl.m:40-61]
      → extra: kATExtraInfoNativeAdSizeKey(NSValue CGSize) + kATNativeAdSizeToFitKey=YES + userId/customData
      → [ATAdManager loadADWithPlacementID:extra:delegate:]               [AtNativeAdapter.m:36-81]
  → 回调 didFinishLoadingADWithPlacementID → listener.onAdLoaded（此时不取 offer）[AtNativeAdapter.m:503-508]
  → isReady = [ATAdManager nativeAdReadyForPlacementID:]（广告位级，非实例级）[AtNativeAdapter.m:89-92]
  → showInContainer:（内部 dispatch_async 主线程）                          [AtNativeAdapter.m:94-338]
      → getNativeAdOfferWithPlacementID:scene:@"default_scene"（此处才消费缓存）
      → 按物料 isExpressAd 分支：模板 → renderer(selfRenderView:nil)
      →                     自渲染 → AtNativeSelfRenderView + getMediaView + registerClickableViewArray + prepare + renderer
      → [container.subviews 全部 removeFromSuperview] → 加入 embededAdView
  → 事件：didShowNativeAdInAdView→onAdShow；didClickNativeAdInAdView→onAdClicked
        didTapCloseButtonInAdView→onAdClosed+remove；didEndPlayingVideoInAdView→onAdClosed+remove；didCloseDetailInAdView→onAdClosed+remove
  → remove（仅 removeFromSuperview）；destroy（remove + 置空引用，**未调用 destroyNative**）[AtNativeAdapter.m:469-494]
```

### 7.2 逐项判断：能复用 vs 需扩展

| 能力 | 现状 | 复用 / 扩展判断 |
|---|---|---|
| 广告类型枚举 | 无显式广告类型枚举；广告类型 = 调用哪个工厂方法。`FlameNativeRenderType` 仅表达渲染偏好 | **复用**。不新增广告类型枚举 |
| 广告对象模型 | `FlameXxxAd` 协议 + `FlameXxxAdImpl` 包装 adapter | **复用** `FlameNativeAdImpl`，新增协议能力 |
| 请求参数 | width/height（Native 允许 height=0）+ userId/userCustomData；Native 未传 `kATExtraInfoNativeAdTypeKey` | **扩展**：宿主自渲染模式对 GDT 传 `kATExtraInfoNativeAdTypeKey=@2`（自渲染），需真机验证收益 |
| 预加载机制 | 无 SDK 级预加载；宿主自行提前 `load`（Demo/客户包 Current+Next 模式） | **复用**现状，不新增预加载层 |
| 缓存策略 | 完全交给 Taku（广告位级缓存）；Flame 不缓存 offer | **复用**。需新增"已消费未渲染 offer"的持有与释放 |
| 广告就绪判断 | 广告位级 `nativeAdReadyForPlacementID:` | **复用**；补充 `getNativeValidAdsForPlacementID:` 作为只读诊断（格式待真机确认） |
| 并发控制 | TK：无。TB：`_generation` + `_destroyed` + stale 回调守卫 | **扩展**：TK 自渲染路径引入与 TB 同构的 generation/destroyed 守卫 |
| 超时与重试 | SDK 无重试；宿主侧 `RetryScheduler`（Demo） | **复用**（不在 SDK 内加） |
| 广告事件回调 | `FlameNativeListener` 5 个方法，**全 @required**，无渲染失败/视频/落地页/收益事件 | **扩展**：追加 `@optional` 回调（源兼容） |
| 收益回调 | 无公开收益 API。Taku `didRevenueForPlacementID:extra:` 仅被插屏（映射成 `onAdReward`）与开屏（忽略）消费；Native/Banner/激励未实现 | **扩展**：Native 新增可选 `onAdRevenue`；既有类型的映射不动 |
| 错误码转换 | 三方 error.code 原样字符串；Flame 自有 `14000~14004 / 15000`；Native 另有字符串码 `"NO_OFFER"` | **复用**；新增码在 §14.5 列出草案 |
| 日志及诊断 | `FlameLogger`（i/d/w/e） | **复用** |
| 广告对象生命周期 | 无状态机；`showInContainer` 异步块无 generation 守卫（靠 `destroy` 置空 placementId 间接保护） | **扩展**：自渲染路径引入显式状态（§16.2） |
| 宿主 ↔ SDK API 契约 | 分离式 load/show；未 ready 调 show 仅打日志不回调 | **复用**；自渲染路径对未 ready / 重复绑定给出明确回调 |

---

## 8. 服务端及跨端契约

| 调查项 | 结论 | 证据 |
|---|---|---|
| 广告类型是否由服务端下发 | **否**。`/api/v1/sdk/init` 解密后实体只有 `pt / aId / aKey / pIds / cv` 五个字段，没有广告类型、渲染类型、场景 | `FlameAppEntity.m:31-54` |
| Placement ID 如何配置 | Flame 后台为每个"Flame 广告位 ID"配置对应平台的广告位 ID，随 `pIds` 下发；广告类型由宿主调用哪个工厂方法决定 | `FlameConfigManager.m:372-376`；doc05 §4-§5 |
| 是否有广告场景配置 | 无。Taku 的 `entryNativeScenarioWithPlacementID:scene:` 场景统计为纯客户端可选调用，Flame 当前未调用 | `ATAdManager+Native.h:91-95`；源码检索 |
| Native 类型是否已存在 | 是（`createNativeAd…`）；服务端无需区分 | `FlameSdk.h:123-125` |
| Native Express 与 Native Self-Render 是否需要区分 | **服务端不需要**（同一 Taku 原生广告位，渲染类型由返回物料决定）。**Taku 后台需要**：广告源类型须与各平台后台代码位类型一致；若要保证只回自渲染物料，建议为宿主自渲染单独配置 Taku 原生广告位（Banner 自渲染先例即"需在后台额外配置一个广告位"） | 官方文档 JDKIwh §1；`FlameSDK_IOS_对接说明0.1.8.1.md:256` |
| 服务端是否支持新增广告类型 | 客户端契约无需任何改动；仅需后台运营为宿主自渲染配置/映射一个 Taku 原生广告位 | 同上 |
| 老版本客户端收到新增广告类型时如何处理 | 不适用：服务端不下发广告类型，老客户端不受影响 | `FlameAppEntity.m` |
| Android 端是否已有原生自渲染实现 | **没有**。`flame-android-sdk`（master @ `0f95984`，Taku core 6.6.40）的 TK Native 仅支持模板：`AtNativeAdapter.java:125-128` 在 `isNativeExpress()` 为假时直接 `FlameLogger.e("暂不支持自渲染信息流广告")`。公开 API 仅 `load / isLoading / isReady / show(FrameLayout) / remove / destroy`，无素材、无绑定 | `flame-android-sdk/main/.../adapter/tk/AtNativeAdapter.java:101-134`；`ads/api/FlameNativeAd.java:5-18` |
| Android 实现中可参考的公共业务契约 | 两点可参考：① Android `FlameNativeListener` 有 `onAdShowFailed(code, desc)`（iOS 没有）；② Android 明文约定"关闭按钮/dislike 关闭，以及视频播放结束时触发 `onAdClosed`，与 iOS TK 对齐" | `FlameNativeListener.java:3-24` |

**结论：本轮不需要服务端、管理后台、Android 任何改动。** 唯一的外部依赖是"后台运营为宿主自渲染准备一个 Taku 原生广告位（建议只挂自渲染类型广告源）"，属配置动作而非契约变更。

---

## 9. 原生自渲染 API 核验矩阵（以 6.5.84 实际头文件为准）

头文件根：`Pods/AnyThinkiOS/core/AnyThinkSDK.xcframework/ios-arm64/AnyThinkSDK.framework/Headers/`（下列"头文件:行"均相对该目录；各头文件 SHA-256 见 `sdk-6.5.84-native-headers.txt`）。

### 9.1 类存在性核验

| 搜索线索类 | 6.5.84 是否存在 | 头文件 |
|---|---|---|
| `ATAdManager` | 存在（Native 扩展在分类 `ATAdManager (Native)`） | `ATAdManager.h` / `ATAdManager+Native.h` |
| `ATNativeAdOffer` | 存在 | `ATNativeAdOffer.h` |
| `ATNativeADView` | 存在 | `ATNativeADView.h` |
| `ATNativeADConfiguration` | 存在 | `ATNativeADConfiguration.h` |
| `ATNativePrepareInfo` | 存在 | `ATNativePrepareInfo.h` |
| `ATNativeADDelegate` | 存在（继承 `ATAdLoadingDelegate`） | `ATNativeADDelegate.h:16` |
| `ATAdLoadingDelegate` | 存在 | `ATAdLoadingDelegate.h` |
| `ATNativeMaterialProtocol`（补充线索） | 存在 | `ATNativeMaterialProtocol.h` |
| `ATImageLoader`（补充线索，图片加载） | 存在，公开单例 | `ATImageLoader.h:15-68` |
| `ATSDKGlobalSetting`（补充线索，缓存清理/过滤器） | 存在 | `ATSDKGlobalSetting.h` |

### 9.2 能力核验矩阵

> 官方 API 页与 6.5.84 头文件有少量出入（见 §23.3 R10 与 `official-docs-taku.md` §D.1），**本矩阵"当前 SDK 实际接口"一列一律以 Pods 内 6.5.84 头文件为准**。

| 能力 | 官方接口（文档 JDKIwh / 内部副本 `doc/tk_doc`） | 当前 SDK 实际接口（6.5.84 头文件） | 是否可用 | 头文件路径 | 版本差异 | 实现建议 |
|---|---|---|---|---|---|---|
| 原生广告加载 | `loadADWithPlacementID:extra:delegate:` | `- (void)loadADWithPlacementID:(NSString *)placementID extra:(NSDictionary *)extra delegate:(id<ATAdLoadingDelegate>)delegate;` | 可用（Flame 已用） | `ATAdManager.h:62-64`（另有 viewController 版 `:66-69`、tkExtra/adxFloorPrice 版 `:71-75`） | 无 | 复用现有 `AtNativeAdapter.loadWithUserId…`（`AtNativeAdapter.m:36-81`） |
| 原生广告就绪判断 | `nativeAdReadyForPlacementID:` | `- (BOOL)nativeAdReadyForPlacementID:(NSString *)placementID;`；`- (ATCheckLoadModel *)checkNativeLoadStatusForPlacementID:`（v5.7.06+）；`- (NSArray<NSDictionary *> *)getNativeValidAdsForPlacementID:`（v5.7.53+） | 可用 | `ATAdManager+Native.h:82, 86, 89` | 无 | 前两者复用；`getNativeValidAds…` 仅作只读诊断，**返回字典格式待真机确认** |
| Native Offer 获取 | `getNativeAdOfferWithPlacementID:` / `…scene:` | `- (nullable ATNativeAdOffer *)getNativeAdOfferWithPlacementID:(NSString *)placementID scene:(NSString *)scene;`（另有无 scene 版 `:70` 与 `showConfig:` 版 `:78-79`） | 可用（Flame 已用） | `ATAdManager+Native.h:70-79` | 无 | 自渲染路径改为"准备素材时显式获取"（§16.3） |
| 广告场景登记 | `entryNativeScenarioWithPlacementID:scene:` | `- (void)entryNativeScenarioWithPlacementID:(NSString *)placementID scene:(NSString *)scene;`（v5.7.91+） | 可用，**纯统计** | `ATAdManager+Native.h:91-95` | 无 | 可选增强：展示前调用，用于 Taku 后台"到达广告场景"漏斗；不影响返回物料 |
| 渲染类型判断 | `nativeAd.isExpressAd` | `@property (nonatomic, assign) BOOL isExpressAd; // affirm by scy 删除 替换成 ATNativeAdRenderType`；`@property (nonatomic, assign) ATNativeAdRenderType nativeAdRenderType;`；`- (ATNativeAdRenderType)getCurrentNativeAdRenderType;` | 可用；**`isExpressAd` 已标注将被删除** | `ATNativeMaterialProtocol.h:108, 118`；`ATNativeADView.h:139`；`ATAdEnums.h:278-281` | 文档仍写 `isExpressAd`；头文件已引入 `nativeAdRenderType` | 两者并用（现有写法 `AtNativeAdapter.m:153` 即如此），后续版本删 `isExpressAd` 不受影响 |
| 素材读取接口 | `ATNativeAdOffer.nativeAd` | `@property(nonatomic, readonly) id<ATNativeMaterialProtocol> nativeAd;`，协议 37 个属性 | 可用 | `ATNativeAdOffer.h:23`；`ATNativeMaterialProtocol.h:18-127` | 无 | 在 TK 适配器内映射为平台无关 `FlameNativeAdMaterial` |
| SDK Media View 获取 | `[nativeADView getMediaView]` | `- (nullable UIView *)getMediaView;`；`- (__kindof UIView*)createMediaView;`（渲染器内部） | 可用 | `ATNativeADView.h:154`；`ATNativeADRenderer.h:24` | 无 | 由 Flame 取出并挂到宿主 `mediaSlotView`；宿主不接触 Taku 类型 |
| 自定义视图创建 | 宿主自建视图类 | 宿主任意 `UIView`；配置项 `renderingViewClass`、`ADFrame`、`mediaViewFrame`、`sizeToFit`、`logoViewFrame`、`adChoicesViewOrigin`、`useCustomPlayer`、`videoPlayType` | 可用 | `ATNativeADConfiguration.h:30-45` | 无 | 宿主提供广告根视图与待绑定子视图；配置由 Flame 组装 |
| 广告素材组件绑定 | `ATNativePrepareInfo` + `loadPrepareInfo:` + `prepareWithNativePrepareInfo:` | `+ (instancetype)loadPrepareInfo:(void(^)(ATNativePrepareInfo *))block;`；`- (void)prepareWithNativePrepareInfo:(ATNativePrepareInfo *)nativePrepareInfo;`；可绑定 15 个槽位 | 可用 | `ATNativePrepareInfo.h:15-35`；`ATNativeADView.h:152` | 无 | Flame 把宿主 `FlameNativeAdRenderSlots` 逐项翻译为 `ATNativePrepareInfo` |
| 点击区域注册 | `registerClickableViewArray:` | `- (void)registerClickableViewArray:(NSArray *)registerClickViewArray;`；`- (NSArray<UIView*>*)clickableViews;` | 可用 | `ATNativeADView.h:178, 82` | 无 | 只注册宿主声明的业务点击区；关闭按钮/广告标识不注册 |
| SDK 渲染接口 | `rendererWithConfiguration:selfRenderView:nativeADView:` | `- (void)rendererWithConfiguration:(ATNativeADConfiguration*)configuration selfRenderView:(UIView *_Nullable)selfRenderView nativeADView:(ATNativeADView *)nativeADView;`；`- (ATNativeADView*)embededAdView;` | 可用 | `ATNativeAdOffer.h:33`；`ATNativeADView.h:77` | 无 | 自渲染传宿主根视图；模板传 `nil`；展示用 `embededAdView` |
| 曝光及点击回调 | `didShowNativeAdInAdView` / `didClickNativeAdInAdView` | 两个 **@required** 方法，签名均带 `adView` | 可用（Flame 已用） | `ATNativeADDelegate.h:20-27` | 无 | 增加 `adView` 归属校验后再转发 |
| 视频生命周期 | `didStartPlayingVideoInAdView` / `didEndPlayingVideoInAdView` | 两个 @optional 方法；另 `videoPlay / videoPause / muteEnable: / isVideoContents / videoPlayTime / videoDuration` | 可用 | `ATNativeADDelegate.h:32-39`；`ATNativeADView.h:72, 99-118` | 无 | 新增可选视频事件；语义见 §23.1 决策项 D1 |
| 收益回调 | `didRevenueForPlacementID:extra:` | `@optional - (void)didRevenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra;`；extra 含 `kATADDelegateExtraPublisherRevenueKey / CurrencyKey / PrecisionKey / AdunitIDKey / NetworkFirmIdKey / NetworkNameKey / FormatKey / ExtraIDKey / CountryKey / AdSourcePriceKey` 等 | 可用；**Flame Native 当前未实现** | `ATAdLoadingDelegate.h:32-34`；`ATAPI.h:23-71` | 无 | 新增可选 `onAdRevenue`（§17.3） |
| Native 广告销毁接口 | `destroyNative` | `- (void)destroyNative;`（注释 "The destroy network native ad"）；另有 `-[ATSDKGlobalSetting removeAllCacheWithPlacementId:]` | 可用；**Flame 当前未调用** | `ATNativeADView.h:125`；`ATSDKGlobalSetting.h:190-192` | 无 | 自渲染路径释放时必须调用；既有路径是否补调用见 §23 决策项 |
| 关闭 / 落地页 / 深链 | `didTapCloseButtonInAdView` / `didCloseDetailInAdView` / `didDeepLinkOrJumpInAdView:result:` | 均为 @optional；`didCloseDetailInAdView` v5.7.47+；`didDeepLinkOrJump…` 目前仅 TopOn ADX 返回 | 可用 | `ATNativeADDelegate.h:42-57` | 无 | 新增可选 `onAdDetailClosed`；点击/跳转完全由 SDK 接管 |
| 广告过滤 | — | `-[ATSDKGlobalSetting addFilter:forPlacementID:]`（`ATAdCustomFilter`：networkFirmIDs / adSourceIDs / networkSlotIDs / ecpmItem / biddingModes）；`-[ATAPI setForbidLoadNetworkFirmIdArray:]` | 可用，**但无"按渲染类型过滤"能力** | `ATSDKGlobalSetting.h:214-221`；`ATAdCustomFilter.h:36-51`；`ATAPI.h:438-442` | 无 | 不能靠客户端过滤保证只回自渲染物料 → 由后台广告位配置保证（§16.3） |

### 9.3 十个关键问题（每项均以当前 SDK 证据回答）

| # | 问题 | 回答 | 证据 |
|---|---|---|---|
| 1 | 获取 Native Offer 是否会消耗 SDK 缓存 | **会**。每调用一次 `getNativeAdOffer…` 消费一条缓存 | 官方文档 JDKIwh §3.1/§3.2（两个修订版均注明"获取后消耗一条广告缓存"）；内部副本 `doc/tk_doc/塔库原生广告对接说明.md:199-200` |
| 2 | 一个 Offer 能否重复渲染 | **官方未说明**。无任何"offer 可重复使用"的接口或文档承诺；官方 Demo 对每个 offer 都新建 `SelfRenderView` + `ATNativeADView`，全仓无重复渲染同一 offer 的代码 → 设计上**按一次性使用**处理：一次取 offer → 一次创建 `ATNativeADView` → 一次 `renderer…`，不可对同一 offer 重复绑定 | 头文件无相关声明（保守口径）；`official-demo-taku-ios.md` §5 |
| 3 | 同一广告位能否同时获取多个独立 Offer | **能**。每次调用返回独立 `ATNativeAdOffer` 对象并各消费一条缓存；缓存条数取决于 Taku 后台广告位配置。运行旁证：单 placement 的 Current+Next 模型实测成立（"不需要双 placement"） | `ATAdManager+Native.h:70-79`；doc36:20-24（**注：doc36 位于 `upgrade/ios-taku-6.5.84` @ `81ccaa8`，未合入基线**） |
| 4 | 如何区分模板和自渲染广告 | 取 offer 后读物料：`nativeAd.isExpressAd`（官方文档写法）或 `nativeAd.nativeAdRenderType == ATNativeAdRenderExpress`（6.5.84 枚举，值 1=自渲染 / 2=模板） | `ATNativeMaterialProtocol.h:108, 118`；`ATAdEnums.h:278-281`；JDKIwh §3 |
| 5 | 自定义 UI 如何绑定广告素材 | 官方三步：① 宿主自建视图并从 `offer.nativeAd` 赋值，创建 `ATNativeADView`，取 mediaView，注册点击；② `loadPrepareInfo:` 绑定**需要展示的控件**（不展示的不绑定）；③ `rendererWithConfiguration:selfRenderView:nativeADView:` | JDKIwh §3.1 步骤 2-7 |
| 6 | 广告视频是否必须使用 SDK 提供的 Media View | **必须获取**。媒体由 `[nativeADView getMediaView]` 提供，宿主自行加入自渲染视图；"优量汇平台不管是视频广告还是图片广告都会返回该值"；官方注意事项：不调用 `getMediaView` 会触发 SDK 警告并"自动兜底渲染" | JDKIwh §3.1 步骤 4；内部副本 `:214`；`official-docs-taku.md` §B.2 |
| 7 | 曝光由 SDK 如何判定 | SDK 通过 `didShowNativeAdInAdView:placementID:extra:` 上报展示（@required）。官方注释：该回调触发时"原生视图已经 didMoveToWindow 了"；且**是否属于有效展示由广告平台按素材展示要求判定**（未触发则可能被判无效展示）。是否还要求可见比例，官方未明文 → **待真机验证** | `ATNativeADDelegate.h:19-22`；`ATNativeADCache.h:32-33`；`official-docs-taku.md` §B.1 / §B.5 |
| 8 | 点击是否由 SDK 自动接管 | **是**。`registerClickableViewArray:` 注册的视图由 SDK 接管点击、跳转并回调 `didClickNativeAdInAdView`。官方：不要把信息流父视图整体注册；关闭按钮无需注册；**mediaView 通常也无需注册（"部分平台甚至不允许添加"）** | `ATNativeADView.h:178`；JDKIwh §3.1；`official-docs-taku.md` §B.2 / §C |
| 9 | 广告移除后如何释放相关资源 | `removeFromSuperview` → `destroyNative` → 置 nil（官方 §5 关闭广告流程）。官方 Demo 另把"销毁 offer"实现为释放对 offer 的强引用（无 SDK 销毁 offer 的接口） | JDKIwh §5；`ATNativeADView.h:125`；`official-demo-taku-ios.md` §3.3 / §3.4 |
| 10 | 如何防止回调与广告实例之间的归属错误 | `ATNativeADDelegate` 所有回调带 `adView` 参数 → 用 `adView == 当前持有 adView` 校验后再转发。**Flame 现有 TK 适配器未做此校验**（`didShowNativeAdInAdView:` 等直接转发），TB 适配器已有同构守卫 | `AtNativeAdapter.m:510-520`；对照 `TbNativeAdapter.m:455-462, 538-545` |

---

## 10. 广告素材能力矩阵

字段均来自 `ATNativeMaterialProtocol.h`（`offer.nativeAd`）与 `ATNativeADView.h`。"必填"指自渲染场景下的业务必要性（协议层面全部 nullable，Flame 必须容忍缺失）。

| 广告素材 | 当前 SDK 字段 | 是否必填 | 是否支持多个素材 | 缺失处理（建议） | 平台限制 |
|---|---|---|---|---|---|
| 广告标题 | `title`（`NSString`） | 强烈建议展示 | 否 | 空串；宿主隐藏标题行 | 以各平台后台素材为准 |
| 广告描述 | `mainText`（`NSString`） | 建议 | 否 | 空串 | — |
| 广告主 | `advertiser`（`NSString`，"name or link"） | 视平台要求 | 否 | 空串 | 部分平台强制展示（待官方注意事项确认，§17.4） |
| Icon | `icon`（`UIImage`）/ `iconUrl` | 视平台 | 否 | 两者皆空 → 占位图 | 部分平台只给 URL |
| 主图 | `mainImage`（`UIImage`）/ `imageUrl` / `mainImageWidth` / `mainImageHeight` | 图片类物料必需 | 否 | URL 为空且无 mediaView → 视为渲染失败并回调 | 视频物料可能无主图 |
| 多图素材 | `imageList`（`NSArray<NSString *> *`） | 否 | **是** | 空数组 | 取决于平台是否返回组图 |
| CTA 按钮文字 | `ctaText`（`NSString`） | 强烈建议 | 否 | 空串 → 宿主自定默认文案（现有内置视图用"了解更多"） | — |
| 广告平台 Logo | `logo`（`UIImage`）/ `logoUrl` / `logoSet`（`NSDictionary`）/ `logoView`（`UIView`）+ `config.logoViewFrame` + `[ATAPI sharedInstance].preferredAdLogoPosition` | **合规必需（官方"需要渲染"，且建议不要隐藏）** | `logoSet` 可含多种样式 | SDK 自 6.2.95 起会在广告视图内**自行添加** logo（默认右下角）；素材带 `logoUrl`/`logo` 时宿主可用 `logoFrame` 自定义位置或自行布局。平台可能不返回 logo 素材 → 由 SDK 兜底 | 部分平台 logo 位置不可精确定位；部分素材 logo 显示在 mediaView 内 |
| Media View | `[nativeADView getMediaView]`（`UIView`，可空）/ `nativeAd.mediaView` / `config.mediaViewFrame` | **必须调用 `getMediaView`**（否则触发 SDK 自动兜底渲染） | 否 | 返回 nil 且非视频物料 → 走主图分支 | 优量汇：图片/视频都会返回；部分平台播完出现遮罩层 |
| 视频比例 | `videoAspectRatio`（宽/高，无值返回 0）/ `videoDuration`（秒，无值 0）/ `isVideoContents` / `videoUrl` | 有视频时建议 | 否 | 0 → 宿主用 16:9 兜底 | — |
| 评分 | `rating`（`NSNumber`） | 否 | 否 | nil → 隐藏 | — |
| 交互类型 | `interactionType`（`ATNativeAdInteractionType`，见 `ATAdEnums.h:199-211`） | 否 | 否 | Unknown → 不展示 | 跳转由 SDK 接管，宿主只用于 UI 提示 |
| 其他 | `source`、`commentNum`、`appSize`、`appPrice`、`mediaExt`、`isVideoMuted`、`nativeMaterialFormat`、`nativeAdType`；`domain` / `warning`（**仅 Yandex**） | 否 | — | 不暴露或空值 | `domain`/`warning` 对国内平台无意义 |

### 10.1 四类内容的区分（决定它们各自归属哪一层）

| 类别 | 内容 | 归属与处理 |
|---|---|---|
| **普通素材数据** | 标题、描述、广告主、CTA、评分、来源、各图片 URL、视频比例/时长、交互类型 | 纯数据。由 TK 适配器读取并**快照**进平台无关的 `FlameNativeAdMaterial`（值类型，与 Taku 对象无引用关系），宿主自由渲染 |
| **SDK 管理对象** | `ATNativeAdOffer`、`id<ATNativeMaterialProtocol>`、`ATNativeADView`、`ATNativeADConfiguration`、`ATNativePrepareInfo` | **只存在于 TK 适配器内部**，绝不进入公共头。`ATNativeADView` 强引用其 renderer 与 `selfRenderView`，适配器须强持有 `ATNativeADView` 直到释放 |
| **SDK 管理视图** | `getMediaView` 返回的媒体视图；SDK 自行添加到广告容器内的平台 logo 视图；"广告"字样与关闭按钮所挂载的行为 | 媒体视图由 Flame 挂到宿主的 `mediaSlotView`；logo 视图由 SDK 放在广告容器内（位置可用 `logoFrame` 指定）；宿主只负责给插槽定位，**不得修改其内容/交互**，不得隐藏 logo |
| **SDK 管理行为** | 有效曝光判定与上报、点击接管与跳转（App Store / 深链 / 落地页）、视频播放与静音、关闭按钮动作、收益回调 | **完全由 SDK 执行**。Flame 与宿主都不得伪造曝光、不得自行打开素材 URL、不得拦截已注册视图的点击 |

### 10.2 统一对象模型分析：能否扩展现有 Flame 广告对象

| 问题 | 判断 | 依据 |
|---|---|---|
| 现有 `FlameNativeAd` 能否直接承载自渲染能力 | 协议只有 7 个方法，且既有一批客户在用 `showInContainer:`。**不建议在原协议上追加方法**：`FlameNativeListener` 已因"全 @required"被记为历史不一致项（doc12:93），再增加协议面会扩大兼容风险 | `FlameNativeAd.h:47-103`；doc05:18 |
| 是否需要新增平台无关 NativeAd 对象 | **需要，但只是"素材值对象 + 插槽描述对象"两个轻量类**，不需要新的广告管理器或新的广告类型 | 与 Banner 先例同构：`FlameBannerAdMaterial`（14 属性）+ `FlameBannerAdRenderSlots`（6 属性） |
| 是否应把 Banner 与 Native 的素材模型合并成一个通用 `FlameAdMaterial` | **不应**（本轮明确不做）。`FlameBannerAdMaterial` 已随 0.1.8 发布并被 Demo/客户使用，合并等于重构已发布 API；两者字段集合差异大（Native 多出视频比例、多图、交互类型等）。重复的是"形式"而非"语义" | `FlameBannerAdMaterial.h:12-33` |
| 宿主是否会依赖 Taku 内部类型 | 不会。公共头只 import UIKit/Foundation；`ATNativeAdOffer` 等仅在 `At*` 前缀文件内出现 | §3 约束 2 |
| 统一封装是否要求宿主直接依赖 Taku | 否，沿用 `id<FlameNativeAd>` 返回协议对象的方式 | `FlameSdk.m:841` |

**结论**：扩展方式 = 在 `FlameNativeAd` 之上叠加一个子协议（新增能力）+ 素材、插槽、收益三个值对象，不引入广告管理器、不引入渲染抽象层、不改动既有协议。

---

## 11. SDK 对外接口影响分析

### 11.1 改动归属划分

| 改动 | 归属 | 说明 |
|---|---|---|
| Offer 的获取 / 持有 / 释放、`ATNativeADView` 创建与销毁、`ATNativePrepareInfo` 翻译、点击注册、素材读取与快照、收益 extra 解析、GDT 类型键、`adView` 归属校验、`destroyNative` | **完全限制在 TK 内部**（`At*` 前缀文件） | 不进公共头，TB 不编译 |
| `FlameNativeAdMaterial` / `FlameNativeAdRenderSlots` / `FlameAdRevenueInfo` 三个值对象 | 不可避免涉及公共接口（新增公共头） | 纯 UIKit/Foundation，无三方类型；两线都编译进产物 |
| 工厂方法 `createSelfRenderNativeAd…` 与子协议 `FlameSelfRenderNativeAd` | 公共接口（纯增量） | 既有 `FlameNativeAd` 协议零修改 |
| `FlameNativeListener` 追加回调 | 公共接口（纯增量，`@optional`） | 既有 5 个方法签名不变 |
| `FlameMediationProvider` 内部协议新增工厂方法 | 内部公共层 | 两线 Provider 都要实现（TB 只需返回现有 adapter） |
| `project.pbxproj` publicHeaders + 伞头 import + 构建脚本断言清单 + 版本号 | 工程/构建 | 见 §3 约束 3-4；版本须双线对齐 |

### 11.2 TB 兼容与降级

| 问题 | 结论 |
|---|---|
| 公共接口扩展后如何确保 TB 兼容 | 新增内容全部是"新增"而非"修改"：既有 10 个公共头的既有声明一行不动；TB 归档只是多出 4 个公共头（3 个值对象 + 1 个协议）与 2 个类方法，既有五类广告行为零变化。构建期对侧符号断言保证 TB 归档零 AT 引用 |
| TB 不支持该功能时应如何安全处理 | 沿用仓内既有先例（Phase 5A.17B，TB SelfRender Banner）：**不创建任何 ToBid 对象、不发请求，同步回调 `onAdError(14003, desc)` 并返回 nil**，日志统一标签 `[TB_SELF_RENDER_NATIVE_UNSUPPORTED]`。Demo 已把 `14003` 归入不可重试错误，不会引起重试风暴 |
| 是否需要新增编译条件或平台能力判断 | **不新增编译宏**。运行期用 `conformsToProtocol(@protocol(FlameNativeSelfRenderAdapterProtocol))` 判断当前 adapter 是否具备自渲染能力；另提供只读查询 `+isSelfRenderNativeSupported`，宿主无需判断 `pt`、无需 import 三方 SDK 即可提前判断 |

### 11.3 兼容性校验口径（供 S5 使用）

- 公共头：`git diff` 既有 10 个头，只允许出现"新增 `@optional` 段/新增方法声明"，不允许修改或删除既有声明。
- ABI：新增协议方法对已编译的宿主二进制无影响（宿主只调用、不实现这些协议）。
- 版本：新增公开 API → 至少 minor 版本号升级，且 TK/TB **同版本原子发布**（既定 MANDATORY 规则）。

---

## 12. 原生自渲染接入方案比较

### 12.1 三方案在当前工程里的真实含义

| 方案 | 定义 | 在 Flame 当前结构下的真实形态 |
|---|---|---|
| **A：Flame 内部完成自渲染** | SDK 提供布局与渲染，宿主只传场景/广告位/容器/布局参数 | **已经存在**：`showInContainer:` + `AtNativeSelfRenderView`（TK）/ `TbNativeSelfRenderView`（TB） |
| **B：宿主应用自主渲染** | Flame 提供统一原生广告实例与素材，宿主自设计 UI，再经 Flame 接口完成绑定与正式渲染 | **缺失**：无素材模型、无绑定接口、无"已消费未渲染 offer"的生命周期 |
| **C：统一底层渲染能力 + 默认样式 + 宿主自定义** | 底层共用广告对象/素材/渲染/生命周期/点击曝光/收益，上层可选默认样式或自定义样式 | **不是新架构**：A 的默认样式已在；只要 B 与 A 共用同一条 Offer/生命周期/事件管线，就是 C。若 B 被另起一条独立管线，反而会制造两套生命周期 |

### 12.2 对比

| 对比维度 | 方案 A（SDK 内置渲染） | 方案 B（宿主自主渲染） | 方案 C（统一底层 + 双入口） |
|---|---|---|---|
| 符合当前架构程度 | 高（现状） | 中：契约形态与 Banner 自渲染先例同构，但若独立成线会出现第二套 Native 生命周期 | **最高**：与 Banner"同一 `FlameBannerAd` 既有 `retrieveAdView` 又有 `bindMaterial`"的双入口结构完全同构 |
| 对外 API 改动 | 0（仅可选补收益回调） | 新增 4 个公共头 + 2 个类方法 + 若干可选回调 | 与 B 相同 |
| TK/TB 隔离 | 天然隔离 | TK 实现在 `At*` 文件；TB 返回 14003 | 同 B；默认样式入口两线都保留 |
| 宿主接入复杂度 | 最低（1 个容器） | 中（需构建 UI、提供插槽、处理就绪/渲染回调、管理实例） | 由宿主自选：简单场景继续用 A，定制场景用 B |
| UI 定制能力 | 无 | 完全自定义 | 完全自定义 + 开箱即用 |
| 曝光与点击可靠性 | 最高（SDK 自己绑定） | 取决于宿主正确绑定；可用误用防护收敛（§16.6） | 同 B；且默认入口保持 A 的可靠性 |
| 多平台兼容性 | 好（TB 已有内置自渲染视图） | 当前仅 TK；TB 明确不支持（14003）；契约本身平台无关，未来 TB 可按同一契约实现 | 同 B |
| 包体影响 | 0 | 仅 Flame 胶水增长（ESTIMATE，§18），零新增依赖 | 与 B 相同（默认样式代码已存在） |
| 开发成本 | 0 | 中 | ≈ B + 很小增量（共用管线） |
| 后续维护成本 | 低 | 中：新增的网络差异集中在一处 | **低于"独立的 B"**：只有一条 Offer/生命周期/事件实现，不存在与 A 分叉 |

### 12.3 推荐

**推荐方案 C 的最小实现**，界定如下，避免过度设计：

1. **只有一条管线**：`AtNativeAdapter` 内的"取 offer → 建配置 → 建 `ATNativeADView` → 渲染 → 事件 → `destroyNative`"由两种展示入口共用。
2. **两个入口**：默认样式 `showInContainer:`（既有行为不变）与宿主绑定 `bindMaterialWithSlots:`（新增）。
3. **不做的事**：不引入渲染器协议/策略层；不新增广告管理器或缓存池；不合并 Banner 与 Native 素材模型；不改 `FlameNativeAd` 既有协议；不改 TB 适配器逻辑。
4. **推荐理由（基于真实结构而非理论扩展性）**：Banner 线已经用"同一协议、双入口"解决了同一类问题并有运行证据；Native 照此扩展成本最低、学习成本最低（宿主已熟悉 `onAdMaterialReady → bindMaterial` 模式）。

---

## 13. 推荐技术架构

```mermaid
flowchart TB
    H["宿主：构建 UI → prepareMaterial → bindMaterialWithSlots:"]
    subgraph PUB["公共层（两线都编译）"]
        F["FlameSdk.createSelfRenderNativeAd…（能力判定：adapter 是否遵守自渲染协议）"]
        IM["FlameNativeAdImpl：状态机 + 转发 + 事件归类"]
        V["FlameNativeAdMaterial / FlameNativeAdRenderSlots / FlameAdRevenueInfo（值对象）"]
    end
    subgraph TKTK["TK 专有（At* 前缀，TB 构建自动排除）"]
        AD["AtNativeAdapter：offer 持有 / 生命周期 / 回调归属校验 / 收益转发"]
        BD["AtNativeSelfRenderBinder：slots → ATNativePrepareInfo / 点击注册 / 受管视图挂载"]
        DV["AtNativeSelfRenderView：默认样式（既有）"]
    end
    T["Taku SDK：ATAdManager / ATNativeAdOffer / ATNativeADView"]
    subgraph TBTB["TB 专有（本专项零逻辑改动）"]
        TB["FlameTBProvider：新工厂返回现有 TbNativeAdapter（不遵守自渲染协议）→ 14003"]
    end
    H --> F --> IM
    IM -->|"遵守自渲染协议"| AD
    IM -->|"不遵守"| ERR["同步 onAdError(14003) + 返回 nil"]
    AD --> BD --> T
    AD -->|"showInContainer:（默认样式）"| DV --> T
    TB --> ERR
```

要点：
- 宿主永远只接触值对象与协议对象；`ATNativeAdOffer` 等不越过 `At*` 文件边界。
- 能力判定放在公共层，TK/TB 无需互相感知。
- 默认样式与宿主绑定共用 `AtNativeAdapter` 内同一份 offer 与同一个 `ATNativeADView` 生命周期。

---

## 14. 公开接口草案（**不冻结**，S1 接口评审后定稿）

设计原则：① 与 Banner 自渲染先例同构，宿主零学习成本；② 纯增量；③ 命名沿用仓内既有习惯（`Material` / `Slots` / `bindMaterial` / `unbindMaterial`）；④ 不暴露任何 Taku 类型与三方广告位 ID。

### 14.1 新增公共头 `FlameNativeAdMaterial.h`（素材值对象）

```objc
/// 交互类型：与 Taku ATNativeAdInteractionType 数值保持一致（TK 适配器零转换）
typedef NS_ENUM(NSInteger, FlameNativeAdInteractionType) {
    FlameNativeAdInteractionTypeUnknown = 0,
    FlameNativeAdInteractionTypeNone = 1,       // 纯展示
    FlameNativeAdInteractionTypeURL = 2,        // 浏览器打开网页
    FlameNativeAdInteractionTypePage = 3,       // 应用内网页
    FlameNativeAdInteractionTypeDownload = 4,   // 下载应用
    FlameNativeAdInteractionTypeOthers = 100
};

@interface FlameNativeAdMaterial : NSObject
/// 实际物料渲染类型（Express 时宿主应改走模板展示，见 14.4）
@property (nonatomic, assign, readonly) FlameNativeRenderType renderType;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *desc;
@property (nonatomic, copy, readonly) NSString *ctaText;
@property (nonatomic, copy, readonly) NSString *advertiser;
@property (nonatomic, copy, readonly) NSString *iconUrl;
@property (nonatomic, copy, readonly) NSString *coverUrl;
@property (nonatomic, copy, readonly) NSArray<NSString *> *imageUrlList;
@property (nonatomic, assign, readonly) CGSize mainImageSize;          // CGSizeZero = 平台未返回
@property (nonatomic, strong, readonly, nullable) NSNumber *rating;
@property (nonatomic, copy, readonly) NSString *source;
@property (nonatomic, assign, readonly) BOOL hasVideo;
@property (nonatomic, assign, readonly) CGFloat videoAspectRatio;      // 宽/高；0 = 未知
@property (nonatomic, assign, readonly) NSTimeInterval videoDuration;  // 秒；0 = 未知
@property (nonatomic, assign, readonly) FlameNativeAdInteractionType interactionType;
@property (nonatomic, assign, readonly) CGSize expressSize;            // 仅 Express 有效
@property (nonatomic, copy, readonly) NSString *logoUrl;               // 平台 logo URL，可空（为空时 logo 由 SDK 自行添加）
@property (nonatomic, copy, readonly) NSString *networkName;           // 来源平台名，可空（诊断用）
@end
```

### 14.2 新增公共头 `FlameNativeAdRenderSlots.h`（插槽描述值对象）

```objc
@interface FlameNativeAdRenderSlots : NSObject
/// 【必填】宿主广告根视图：包含全部广告元素。绑定后由 SDK 纳入广告容器参与曝光判定
@property (nonatomic, weak) UIView *adRootView;
/// 【有视频时必填】媒体插槽：SDK 把媒体视图挂载至此并铺满 bounds
@property (nonatomic, weak, nullable) UIView *mediaSlotView;
/// 【可选】平台 logo 在 adRootView 坐标系内的位置与大小；CGRectZero = SDK 默认（右下角 50×50，与现有内置样式一致）
/// 背景：Taku SDK 自 6.2.95 起会在广告视图内自行添加 logo，官方建议不要隐藏
@property (nonatomic, assign) CGRect logoFrame;

// —— 宿主自有视图：传入则由 SDK 填充对应素材并参与渲染；不展示的元素不传（"不展示的不需要绑定"）
@property (nonatomic, weak, nullable) UILabel *titleLabel;
@property (nonatomic, weak, nullable) UILabel *descLabel;
@property (nonatomic, weak, nullable) UILabel *ctaLabel;
@property (nonatomic, weak, nullable) UILabel *advertiserLabel;
@property (nonatomic, weak, nullable) UILabel *ratingLabel;
@property (nonatomic, weak, nullable) UIImageView *iconImageView;
@property (nonatomic, weak, nullable) UIImageView *mainImageView;
/// 【必填】关闭按钮：SDK 接管点击并回调 onAdClosed（官方合规指南要求自渲染广告必须"一键关闭"）；不要加入 clickableViews
@property (nonatomic, weak, nullable) UIButton *dislikeButton;

/// 【强烈建议】业务点击区域。不要传 adRootView 整体，不要传 dislikeButton
@property (nonatomic, copy) NSArray<UIView *> *clickableViews;
/// 是否由 SDK 在广告根视图左上角加一枚"广告"字样（官方合规指南要求"明确的广告字样"）；默认 YES。宿主自行渲染了"广告"字样时置 NO
@property (nonatomic, assign) BOOL showsAdBadge;
@end
```

### 14.3 新增公共头 `FlameSelfRenderNativeAd.h`、`FlameAdRevenueInfo.h` + 既有头追加

```objc
/// 宿主自渲染原生广告：在既有 FlameNativeAd 之上叠加能力
@protocol FlameSelfRenderNativeAd <FlameNativeAd>
/// 当前素材快照；未准备或已释放时为 nil
@property (nonatomic, strong, readonly, nullable) FlameNativeAdMaterial *material;
/// 准备素材：消费一条广告缓存并生成快照。须在主线程、onAdLoaded 之后调用
- (BOOL)prepareMaterial;
/// 绑定并渲染。须在主线程、material 就绪之后调用；重复绑定返回 NO
- (BOOL)bindMaterialWithSlots:(FlameNativeAdRenderSlots *)slots;
/// 解绑并释放当前广告（卸载 SDK 受管视图）；之后需重新 load
- (void)unbindMaterial;
@end

// FlameAdRevenueInfo.h：收益快照值对象，字段见 §17.3
// FlameSdk.h 追加
+ (BOOL)isSelfRenderNativeSupported;
+ (nullable id<FlameSelfRenderNativeAd>)createSelfRenderNativeAdWithViewController:(UIViewController *)viewController
                                                                       placementId:(NSString *)placementId
                                                                          listener:(id<FlameNativeListener>)listener;

// FlameNativeAd.h：FlameNativeListener 末尾追加 @optional 段（既有 5 个方法不动）
@optional
- (void)onAdMaterialReady:(FlameNativeAdMaterial *)material;
- (void)onAdRenderSuccess;
- (void)onAdRenderFailed:(NSString *)code desc:(NSString *)desc;
- (void)onAdRevenue:(FlameAdRevenueInfo *)revenue;   // 值对象字段见 §17.3
- (void)onAdVideoStart;
- (void)onAdVideoEnd;
- (void)onAdDetailClosed;
```

### 14.4 调用示例（Swift，示意）

```swift
func configure(placementId: String, in vc: UIViewController) {
    // 1. 创建（TB 线返回 nil 并回调 14003；可先用 FlameSdk.isSelfRenderNativeSupported() 判断）
    let ad = FlameSdk.createSelfRenderNativeAd(with: vc, placementId: placementId, listener: listener)
    self.ad = ad

    // 2. 广告位有缓存了（onAdLoaded）→ 宿主决定要展示时才"准备素材"，此时才消费一条缓存
    listener.onLoaded = { [weak self] in
        self?.ad?.prepareMaterial()        // 主线程调用；返回 false 表示缓存已被其他实例取走
    }

    // 3. 素材就绪 → 按素材构建 UI → 绑定
    listener.onMaterialReady = { [weak self] material in
        guard let self = self, let ad = self.ad else { return }
        if material.renderType == .express {
            // 平台返回了模板物料：只给根视图即可，SDK 用模板渲染（见下方"模板兜底"）
        } else {
            self.buildUI(with: material)   // 高度按 videoAspectRatio / mainImageSize 自适应
        }
        let slots = FlameNativeAdRenderSlots()
        slots.adRootView    = self.adRootView
        slots.mediaSlotView = material.hasVideo ? self.mediaSlot : nil
        slots.titleLabel    = self.titleLabel      // 传入则由 SDK 填充素材
        slots.ctaLabel      = self.ctaLabel
        slots.dislikeButton = self.closeButton     // 必填：官方要求自渲染广告可一键关闭
        slots.clickableViews = [self.titleLabel, self.ctaLabel, self.mediaSlot]   // 不要放 adRootView / closeButton
        ad.bindMaterial(withSlots: slots)          // 平台 logo 由 SDK 放在右下角；"广告"字样默认由 SDK 添加
    }

    listener.onAdClosed = { [weak self] in self?.collapseAdCell() }
    ad?.load(withUserId: "", userCustomData: "", width: contentView.bounds.width, height: 0)
}

override func prepareForReuse() {
    super.prepareForReuse()
    ad?.unbindMaterial()   // 一个 cell 对应一个广告实例；复用前必须解绑
    ad?.destroy()
    ad = nil
}
```

**模板兜底（同一广告位混有模板源时）**：`material.renderType == .Express` 时，宿主只需提供 `adRootView`（尺寸参考 `material.expressSize`），SDK 以模板方式渲染进根视图；宿主也可选择不绑定并 `unbindMaterial()` 放弃该条。彻底规避方式是在 Taku 后台为自渲染单独建广告位、只挂自渲染类型广告源。

### 14.5 错误码草案

| 场景 | 错误码 | 说明 |
|---|---|---|
| TB 线创建自渲染实例 | `14003`（既有 `ERROR_CODE_UNSUPPORTED_PLATFORM`） | 同步回调 + 返回 nil |
| 插槽不合法（缺 `adRootView`、缺 `dislikeButton`、有视频但缺 `mediaSlotView`、非主线程调用） | `14002`（既有 `ERROR_CODE_INVALID_PARAM`） | `bind…` 同步返回 NO 并回调 |
| `prepareMaterial` 时缓存已被其他实例消费 | `"NO_OFFER"`（既有字符串码，`AtNativeAdapter.m:114`） | 建议在 S1 提升为 `FlameErrorCode.h` 常量 |
| 物料缺失必需字段 | `"NO_MATERIAL"`（Banner 先例 `AtBannerAdapter.m:272`） | 同上 |
| 状态错误（未 prepare 就 bind、重复绑定、已解绑再 bind） | `INVALID_STATE`（新增） | 同步返回 NO + 日志；是否回调由 S1 定 |
| 平台渲染失败 / 视图层级不合法 | `RENDER_FAILED`（新增） | 经 `onAdRenderFailed:desc:` 回调 |

---

## 15. 内部类职责

| 类 / 文件 | 职责 | 归属 | 改动类型 |
|---|---|---|---|
| `FlameNativeAdMaterial` | 素材快照（只读属性），与 Taku 对象无引用关系 | 公共 | 新增 |
| `FlameNativeAdRenderSlots` | 插槽描述（weak 引用宿主视图） | 公共 | 新增 |
| `FlameAdRevenueInfo` | 收益快照 | 公共 | 新增 |
| `FlameSelfRenderNativeAd`（协议） | 自渲染能力协议 | 公共 | 新增 |
| `FlameNativeListener` | 追加 `@optional` 回调 | 公共 | 修改（纯增量） |
| `FlameSdk` | 新增工厂 + `isSelfRenderNativeSupported`；沿用"isInitialized → getPId → currentProvider → provider 工厂 → Impl"守卫序列 | 公共 | 修改 |
| `FlameNativeAdImpl` | 实现新协议；持有实例状态机（§16.2）；把 adapter 回调按 generation 归类后转发 | 公共内部 | 修改 |
| `FlameNativeSelfRenderAdapterProtocol`（新内部协议） | 声明 adapter 自渲染能力：`prepareMaterial / bind… / unbind / material` | 内部公共 | 新增 |
| `FlameMediationProvider` | 新增 `createSelfRenderNativeAdapter…`（@required） | 内部公共 | 修改 |
| `AtNativeAdapter` | 遵守新内部协议；负责 offer 持有/释放、`ATNativeADView` 生命周期、`adView` 归属校验、`destroyNative`、收益转发、GDT 类型键、重复 `onAdLoaded` 去重 | TK 专有 | 修改 |
| `AtNativeSelfRenderBinder`（新） | `FlameNativeAdRenderSlots` → `ATNativePrepareInfo` 翻译、点击注册、受管视图挂载、`ATNativeADConfiguration` 组装、图片填充（`ATImageLoader`） | TK 专有 | 新增（`At` 前缀确保被 TB 排除） |
| `AtNativeSelfRenderView` | 默认样式，保持不变 | TK 专有 | 不改 |
| `FlameTKProvider` | 新增工厂方法 | TK 专有 | 修改 |
| `FlameTBProvider` | 新增工厂方法，返回现有 `TbNativeAdapter`（不遵守自渲染协议） | TB 专有 | 修改（1 个方法） |
| `TbNativeAdapter` 及其余 TB 文件 | — | TB 专有 | **不改** |
| `xcFramework_build.sh` | `EXPECT_GLUE_SYMBOLS` / `OTHER_LINE_SYMBOLS` 补 `AtNativeSelfRenderBinder` | 构建 | 修改 |
| `project.pbxproj` + `flame_sdk_ios.h` | 登记 4 个新公共头 | 工程 | 修改 |

---

## 16. 广告加载、渲染与生命周期设计

### 16.1 完整时序图

```mermaid
sequenceDiagram
    autonumber
    participant H as 宿主
    participant I as FlameNativeAdImpl
    participant A as AtNativeAdapter
    participant T as Taku SDK
    H->>I: loadWithUserId:…width:height:
    I->>A: load…
    A->>T: loadADWithPlacementID:extra:delegate:
    T-->>A: didFinishLoadingADWithPlacementID:
    A-->>H: onAdLoaded（每轮 load 至多一次）
    H->>I: prepareMaterial（主线程）
    I->>A: prepareMaterial
    A->>T: getNativeAdOfferWithPlacementID:scene:
    T-->>A: ATNativeAdOffer（消费一条缓存）
    A->>A: 读 offer.nativeAd → 生成素材快照并持有 offer
    A-->>H: onAdMaterialReady(material)
    H->>H: 按素材构建 UI
    H->>I: bindMaterialWithSlots:（主线程）
    I->>A: bind…
    A->>T: ATNativeADView initWithConfiguration:currentOffer:placementID:
    A->>T: getMediaView → 挂载到 mediaSlotView
    A->>T: registerClickableViewArray:
    A->>T: prepareWithNativePrepareInfo:
    A->>T: rendererWithConfiguration:selfRenderView:nativeADView:
    A->>A: 把 embededAdView 放进宿主视图层级
    A-->>H: onAdRenderSuccess
    T-->>A: didShowNativeAdInAdView（SDK 判定有效曝光）
    A-->>H: onAdShow
    T-->>A: didRevenueForPlacementID:extra:
    A-->>H: onAdRevenue(info)（SDK 回调原样转发）
    Note over H,T: 用户点击已注册视图 或 关闭按钮（跳转完全由 SDK 接管）
    T-->>A: didClickNativeAdInAdView / didTapCloseButtonInAdView
    A-->>H: onAdClicked / onAdClosed
    H->>I: unbindMaterial（或 destroy）
    A->>T: removeFromSuperview → destroyNative
```

**与任务书给出的示意流程相比，按 6.5.84 官方要求校正的点**：

| 校正点 | 依据 |
|---|---|
| "获取 Offer"必须先于"创建广告容器视图"：`ATNativeADView` 以 `currentOffer:` 初始化，`getMediaView` 依赖该视图 | `ATNativeADView.h:174`；JDKIwh §3.1 步骤 3-4 |
| "注册点击"与"绑定素材组件"都应在"调用渲染"之前；"挂载到视图层级"应在"调用渲染"之后 | JDKIwh §3.1 完整展示代码；`ATNativeADView.h:47-49`（渲染在 `willMoveToSuperview` 触发） |
| "广告场景登记"（`entryNativeScenario…`）是可选统计，放在取 offer 之前，不影响物料 | `ATAdManager+Native.h:91-95` |
| "读取素材"与"判断渲染类型"是同一步：都读 `offer.nativeAd` | `ATNativeMaterialProtocol.h:108, 118` |
| "收益回调"不是点击的子事件：它是曝光级回调，与点击/关闭并列 | `ATAdLoadingDelegate.h:32-34` |
| 销毁必须调用 `destroyNative`，仅 `removeFromSuperview` 不够 | JDKIwh §5 |
| 模板物料不得走自渲染绑定：应直接以 `selfRenderView:nil` 渲染；否则 SDK 判定为集成错误并"自动兜底渲染" | `official-docs-taku.md` §B.2 |
| mediaView 需在"创建广告容器视图之后、注册点击/绑定/渲染之前"获取，且**不加入**点击注册 | `official-docs-taku.md` §B.2 |

### 16.2 生命周期状态机

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Loading : load()
    Loading --> Idle : onAdError 加载失败
    Loading --> Ready : onAdLoaded 广告位缓存就绪
    Ready --> Loading : load()
    Ready --> MaterialReady : prepareMaterial 成功，消费一条缓存
    Ready --> Ready : prepareMaterial 无可消费缓存，onAdError NO_OFFER
    MaterialReady --> Rendered : bindMaterialWithSlots 成功
    MaterialReady --> Released : unbind 或 destroy，未渲染的 offer 作废
    Rendered --> Released : onAdClosed 或 unbind
    Released --> Loading : load() 实例可复用
    Idle --> [*] : destroy()
    Loading --> [*] : destroy()，迟到回调全部丢弃
    Ready --> [*] : destroy()
    MaterialReady --> [*] : destroy()
    Rendered --> [*] : destroy()
```

| 状态 | 含义 | `isReady` | `material` | 允许的调用 |
|---|---|---|---|---|
| Idle | 未加载 | NO | nil | `load` / `destroy` |
| Loading | 已发起请求 | 广告位级结果 | nil | `destroy` |
| Ready | 广告位有缓存，本实例尚未取 offer | YES | nil | `prepareMaterial` / `load` / `destroy` |
| MaterialReady | 已持有 1 个未渲染 offer | 广告位级结果 | 非 nil | `bindMaterialWithSlots:` / `showInContainer:`（默认样式）/ `unbindMaterial` / `destroy` |
| Rendered | 已渲染 | — | 非 nil | `unbindMaterial` / `remove` / `destroy` |
| Released | 本条广告已结束，offer 已释放 | — | nil | `load` / `destroy` |

> 状态机放在平台无关的 `FlameNativeAdImpl`，TK 适配器只执行 Taku 调用；TB 因不进入该状态机而零改动。未新增任何"管理层/缓存池"。

### 16.3 广告缓存与 Offer 消费机制

| 主题 | 设计 |
|---|---|
| 缓存归属 | 缓存始终属于 Taku 广告位，Flame 不自建缓存池，不改写 Taku 缓存策略 |
| 何时消费 | 保持现有原则"不展示就不消费"：`load → onAdLoaded` **不取 offer**；宿主确认要展示时调 `prepareMaterial` 才消费。与 Banner 自渲染"加载完成即取"不同，原因是信息流场景多条实例同时 READY，提前消费会把广告浪费在不可见的 cell 上 |
| 一个 offer 一条广告 | 取出后由适配器强持有，直到 `unbind` / `destroy`；不可对同一 offer 二次绑定 |
| 取不到 offer | `prepareMaterial` 返回 NO，回调 `onAdError("NO_OFFER")`，状态回到 Ready；宿主可再次 `load` |
| 未渲染就释放 | 被消费但从未渲染的 offer 无法退回缓存（SDK 无归还接口）→ 只能作废。通过"晚消费"把浪费限制在"宿主已决定展示却未绑定"的窗口 |
| 只读诊断 | `getNativeValidAdsForPlacementID:` 可在不消费的前提下查询缓存（字典格式待真机确认），仅供日志/排障 |
| 混合物料 | 取到的 offer 可能是模板物料 → 交由 §14.4 模板兜底处理 |
| GDT 类型键 | 宿主自渲染模式对请求追加 `kATExtraInfoNativeAdTypeKey = @2`（自渲染），效果需真机验证后再决定是否默认开启 |

### 16.4 多广告实例管理

| 场景 | 设计 |
|---|---|
| 实例与 cell 的关系 | **一个 `FlameSelfRenderNativeAd` 实例对应一个展示位（一个 cell/一个卡片）**，由宿主持有；实例不跨 cell 复用当前素材 |
| 同广告位多实例并发 | 多个实例共用同一广告位缓存。`isReady` 是广告位级结果，`prepareMaterial` 每次只消费一条，因此先到先得；后到者得到 `NO_OFFER` 后自行 `load`。这是 Taku 广告位缓存模型的固有特性，SDK 内不做排队 |
| 重复 `onAdLoaded` | Taku 的 `didFinishLoadingADWithPlacementID:` **可能重复回调**（已在旧 Demo 实测并导致"二次 show 消费另一条 offer"）。新路径在 `FlameNativeAdImpl` 内按"每轮 `load` 至多转发一次"去重 |
| Current+Next 预加载 | 两个实例各自 `load`，展示 current 时让 next `prepareMaterial`。该模式在单广告位上已有运行旁证（doc36，未合入基线） |
| 官方信息流做法（参照） | 官方 Demo `FeedSelfRenderVC`：广告 cell **不复用**（每次新建）；数据模型强持有 offer + adView，一条广告一个 offer；在 cell 即将出列时取 offer 并**立即发起下一次 load**；关闭时按 `adView` 身份定位并 `destroyNative`。没有 `willDisplayCell` / `prepareForReuse` 处理 | `official-demo-taku-ios.md` §3.5 |
| 并发加载去重 | 继续交给 Taku（`checkNativeLoadStatusForPlacementID:` 反映广告位级加载中状态），Flame 不拦截 |

### 16.5 异步回调归属

| 风险 | 防护 |
|---|---|
| A 实例的视图回调串到 B 实例 | Taku 回调带 `adView` → 适配器校验 `adView == 当前持有 adView` 后才转发 |
| 销毁后迟到回调 | 引入与 TB 适配器同构的 `_destroyed` + `_generation` 守卫；`destroy` 后 `listener` 置空，任何异步块先判 generation |
| 同一条广告的重复曝光/收益回调 | 每轮渲染一个 generation；回调先过 `adView` 归属校验与销毁守卫。**同一轮内 SDK 的重复回调不去重**（是否算重复曝光由平台判定），仅打诊断日志 |
| 旧 cell 复用后收到旧素材回调 | 素材就绪回调经 generation 绑定；宿主按 §14.4 在 `prepareForReuse` 解绑 |

### 16.6 广告销毁、资源释放与误用防护

| 动作 | 行为 |
|---|---|
| `unbindMaterial` | 卸载 SDK 受管视图 → `embededAdView.removeFromSuperview` → `destroyNative` → 释放 offer 与 `ATNativeADView` → `material = nil` |
| `destroy` | 先执行释放，再置空 listener / viewController / placementId；此后任何调用都是 no-op |
| 既有 `showInContainer:` 路径 | **本专项不改其行为**。其"销毁时未调用 `destroyNative`"属既有问题，是否顺带修复列为 §23 决策项 |

**误用防护（宿主侧常见错误 → SDK 行为）**：
- 把 `adRootView` 整体放进 `clickableViews` → SDK 过滤掉根视图与 `dislikeButton`，只保留叶子业务视图；若过滤后为空则自动使用已绑定的可点击素材视图（图标/标题/CTA/主图）兜底，并打 warning。
- 有视频却没给 `mediaSlotView` → `bind` 返回 NO + `onAdRenderFailed`，不渲染残缺广告。
- 非视频物料但 SDK 仍返回 mediaView（如优量汇图片广告）而宿主没给插槽 → Flame 仍会调用 `getMediaView`（满足官方"必须获取"的集成要求），但不挂载，并打 warning；展示是否有效以 `onAdShow` 是否到来为准。
- 任何情况下 Flame 都会调用 `getMediaView` 与 `prepareWithNativePrepareInfo:`，避免触发 SDK 的"集成错误自动兜底渲染"（官方列出的诱因：未调用 loadPrepareInfo、未调用 getMediaView、offer 为模板广告）。
- 模板物料不进入自渲染绑定分支（直接 `selfRenderView:nil` 渲染），同样避免触发上述兜底。
- 同一实例重复 `bind` → 第二次返回 NO + `INVALID_STATE`。
- 缺少 `dislikeButton` → `bind` 返回 NO + `14002`。依据：官方合规指南要求"开发者使用自渲染方式展示广告时，请务必保证具备广告关闭选项且保证一键关闭"。
- "广告"字样：`showsAdBadge` 默认 YES，Flame 在广告根视图左上角添加"广告"标识；宿主自行渲染了该字样时置 NO。依据：官方要求"务必保证广告中有明确的广告字样和广告来源标识"。
- 非 `Express` 物料却未提供任何业务点击区、也未绑定任何可点击素材视图 → 渲染照常进行，但 SDK 打 warning 提示"广告将不可点击"。

### 16.7 关键对象持有关系

```text
宿主 ──强──> id<FlameSelfRenderNativeAd>（FlameNativeAdImpl）──强──> AtNativeAdapter
FlameNativeAdImpl ──weak──> listener / viewController
AtNativeAdapter ──strong──> ATNativeAdOffer（当前未渲染或已渲染的那一条）
AtNativeAdapter ──strong──> ATNativeADView ──strong──> renderer + selfRenderView(=宿主 adRootView)
宿主视图层级 <───Subview──── embededAdView（含宿主 adRootView 与 SDK 受管视图）
FlameNativeAdRenderSlots ──weak──> 全部宿主视图（只在 bind 调用期间使用，不长期持有）
```

- 没有闭包强引用环：所有异步块使用 `weak self`（沿用 TB 适配器做法）。
- `ATNativeADConfiguration.delegate` 与 `ATNativeADView.delegate` 均为 weak → 适配器必须被 `FlameNativeAdImpl` 强持有至释放（现状已如此）。

### 16.8 异常场景

| 场景 | 处理 |
|---|---|
| 广告未就绪时请求展示 | `prepareMaterial` 仅在 Ready 状态有效；其他状态返回 NO（`INVALID_STATE`），不静默（区别于既有 `showInContainer:` 的"只打日志"） |
| 广告加载失败 | `onAdError(code, desc)` 透传三方码；状态回 Idle；重试策略仍由宿主负责 |
| 广告缓存已消费 | `prepareMaterial` → `NO_OFFER`；宿主重新 `load` |
| 广告素材缺失 | 必需字段缺失（Express 之外既无主图 URL、也无 mediaView）→ `NO_MATERIAL`，并立即释放该 offer |
| 图片下载失败 | `iconImageView` / `mainImageView` 由 `ATImageLoader` 异步填充；失败则保持占位，不影响曝光与点击 |
| 视频素材加载异常 | 媒体视图由 SDK 管理，SDK 负责降级（如显示封面）；Flame 只转发 `onAdVideoStart/End` |
| 页面提前退出 | 宿主在 `deinit` / `prepareForReuse` 调 `unbindMaterial` 或 `destroy` |
| 宿主容器已经销毁 | `bind` 时校验 `adRootView` 非 nil；渲染后宿主容器被释放 → 宿主必须解绑，否则适配器持有的 `ATNativeADView` 会随实例存活到 `destroy`（不会崩溃，但占用资源） |
| 同一广告实例重复渲染 | 第二次 `bind` 返回 NO；要换一条广告必须重新 `load → prepareMaterial` |
| 同一广告位多个实例并发 | 见 §16.4 |
| 广告关闭后收到异步回调 | generation 守卫丢弃 |
| App 前后台切换 | 视频暂停/恢复由 SDK 媒体视图处理；Flame 不额外干预；曝光只以 SDK 回调为准 |
| 信息流 Cell 复用 | 见 §16.4；`prepareForReuse` 必须解绑 |
| 模板广告与自渲染广告返回类型不一致 | `material.renderType` 明示；模板走 §14.4 兜底 |
| 广告销毁后媒体资源未释放 | `unbind/destroy` 必达 `destroyNative`；S4 用内存与视频实例计数验证 |

---

## 17. 曝光、点击、收益及合规分析

> 官方依据：《自渲染广告注意事项》（https://help.takuad.com/docs/5TawUxxP ，两个修订版分别标注 2025-01-11 / 2025-10-10，均已读全文，摘录见 `official-docs-taku.md` §B / §D.0）、《原生广告》（JDKIwh，§A）、《iOS 常见问题》（wLmoer，§C）、《隐私合规指南》与回调信息等（§D）。头文件依据见 §9。

### 17.1 有效曝光

| 问题 | 结论 | 依据 |
|---|---|---|
| UI 渲染完成与有效曝光的区别 | `bind…` 返回 / `onAdRenderSuccess` 只表示 Flame 已完成绑定并调用了渲染接口，**不代表曝光**。有效曝光只以 SDK 回调 `didShowNativeAdInAdView:placementID:extra:` 为准 → 转发为 `onAdShow` | `ATNativeADDelegate.h:19-22` |
| 广告挂载与广告曝光的区别 | 官方注释明确："到这里说明原生视图已经 didMoveToWindow 了"（指 `didShowNativeAdInAdView` 触发时）——曝光判定与广告视图进入窗口及平台对素材展示要求的满足程度都有关，挂载本身不等于曝光 | `official-docs-taku.md` §B.5 |
| SDK 实际曝光回调 | `didShowNativeAdInAdView`（@required），回调参数带 `adView`，可做归属校验 | `ATNativeADDelegate.h:20-22` |
| 不同广告平台的有效曝光要求 | 平台各有素材展示要求；官方："如果没有触发到展示成功的回调，可能被广告平台判断为无效的展示，需要您检查 UI 素材是否添加，或重新设计样式布局"；"不同平台渲染要求不同，需确保所有广告平台均能正常填充、展示并触发 didShowNativeAdInAdView 回调"。例：穿山甲要求渲染 `titleLabel` 或 `textLabel`、至少一张图片（icon / mainImage / mediaView）、AdLogo 必须显示 | §B.1 / §B.6；`official-docs-taku.md` §D.8 |
| 曝光事件接入现有回调的方式 | 沿用既有 `onAdShow`，不新增曝光事件；新增的只是 `adView` 归属校验与销毁后丢弃 | `AtNativeAdapter.m:516-520`（现状直接转发） |
| 重复曝光的处理方式 | **以 SDK 为准，Flame 不去重、不合并**：同一轮渲染内 SDK 若再次回调 `didShow`（例如滚出后滚回），原样转发；Flame 只拦截"归属错误"与"销毁后迟到"两类无效回调，并打诊断日志 | 设计决定（见 §16.5） |
| 页面不可见时的广告处理 | 视频暂停/恢复由 SDK 媒体视图处理；Flame 不在不可见时触发任何上报；宿主可对长期不可见的 cell 调 `unbindMaterial` 释放资源 | 设计决定 |

**红线（落实到设计与验收）**：Flame 与宿主都不得伪造曝光、不得手工触发展示回调、不得在未收到 `didShowNativeAdInAdView` 时把广告算作"已展示"。

### 17.2 点击及广告交互

| 问题 | 结论 | 依据 |
|---|---|---|
| 哪些广告组件需要注册点击区域 | 宿主的业务点击区：标题、描述、CTA、图标、主图等**叶子视图** | JDKIwh §A.3 |
| 点击区域是否存在平台特殊限制 | **mediaView 通常不注册**：官方注释"通常有视频内容时无需绑定 mediaView 到点击事件，部分平台甚至不允许添加"（→ 解答 §22.1 的 V2） | §B.2 |
| 广告关闭按钮与广告点击区域如何隔离 | `dislikeButton` 经 `ATNativePrepareInfo.dislikeButton` 绑定，由 SDK 接管并回调 `didTapCloseButtonInAdView`；**不得**把它或父视图放进 `registerClickableViewArray` | JDKIwh；§C"原生自渲染信息流点击没有反应" |
| Media View 如何处理交互 | 完全由 SDK 管理（播放、封面、播完遮罩、点击）；Flame 只负责把它挂到 `mediaSlotView` | §B.2 / §B.4 |
| Deep Link、应用商店及落地页跳转机制 | 全部由 SDK 接管；应用内落地页依赖 `config.rootViewController`（Flame 传入创建实例时的 viewController）；`didDeepLinkOrJumpInAdView:result:` 目前仅 TopOn ADX 回调 | `ATNativeADConfiguration.h:34`；`ATNativeADDelegate.h:53-57` |
| 点击回调如何接入现有业务事件 | 沿用既有 `onAdClicked`（源自 `didClickNativeAdInAdView`） | `AtNativeAdapter.m:510-514` |
| 广告详情页返回后的状态处理 | SDK 回调 `didCloseDetailInAdView`；广告仍可继续展示与点击。新自渲染路径建议只回调 `onAdDetailClosed`，不当作关闭（决策项 D1） | `ATNativeADDelegate.h:46-50`；Demo 两代均只打日志 |

**红线**：禁止通过自行打开素材 URL（`videoUrl` / `imageUrl` 等）的方式绕过 SDK 的广告点击链路；`FlameNativeAdMaterial` 只提供素材 URL 供**展示**用途，文档须明示不得用于跳转。

### 17.3 收益回调

| 项目 | 结论 |
|---|---|
| SDK 接口 | `ATAdLoadingDelegate` 的 `@optional - (void)didRevenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra;`（`ATAdLoadingDelegate.h:32-34`）；`ATNativeADDelegate` 继承之。Flame 现有 `AtNativeAdapter` **未实现**该方法 |
| Placement ID | 回调参数与 `kATADDelegateExtraAdunitIDKey` 都是 **Taku 广告位 ID**；对外的 `FlameAdRevenueInfo.placementId` 应给 **Flame 广告位 ID**（宿主只认识它，契约见 doc05 §6），由 Impl 在创建时保存的 Flame 广告位 ID 回填 |
| 广告场景 | Flame Native 当前固定 `scene = "default_scene"`（`AtNativeAdapter.m:108-109`）且未调用场景登记。官方回调信息表注明 `scenario_id`"仅激励视频和插屏广告支持" → `FlameAdRevenueInfo` **不设** `scene` 字段 |
| 广告平台 | `kATADDelegateExtraNetworkFirmIdKey`（数值）/ `kATADDelegateExtraNetworkNameKey`（名称） |
| 广告类型 | `kATADDelegateExtraFormatKey` |
| 广告实例标识 | `kATADDelegateExtraIDKey`（头文件注释 "a unique ID generated for each impression"） |
| 收益金额 | `kATADDelegateExtraPublisherRevenueKey`（头文件注释 "impression revenue"） |
| 币种 | `kATADDelegateExtraCurrencyKey`（如 "USD"；国内平台通常为 CNY，**以真机日志为准**） |
| 收益精度 | `kATADDelegateExtraPrecisionKey`（"eCPM precision"） |
| 回调时机 | 官方注释为"获得展示收益"，属曝光级回调，与点击/关闭并列；官方"三方收益回传（SDK v6.4.12 以上）"指引即推荐在该回调里上报收入（v6.4.12 以下则推荐在展示回调里上报）。**具体触发点与是否需后台开关，官方未说明 → 真机确认（V6）** |
| 字段类型（官方回调信息表） | `publisher_revenue`：double（"获取本次展示带来的收益"）；`currency`：String（如 "USD"）；`precision`：String（`publisher_defined` / `estimated` / `exact` / `ecpm_api`）；`adunit_format`：String（"Native" 等）；`id`：String（"每次广告展示生成的唯一ID"）；`network_firm_id`：int；`adsource_price`：double。官方表未列 `kATADDelegateExtraNetworkNameKey`（头文件有） |
| 服务端上报 | Flame 当前**没有任何** SDK → 服务端的收益上报通道；本专项不新增（决策项 D4） |
| 重复回调处理 | 按 SDK 原样转发；只拦截归属错误与销毁后的迟到回调 |
| 如何沿用现有体系 | 现有体系 = "各广告类型把平台回调映射为 `Flame*Listener` 事件"。其中 Taku 收益回调目前只被插屏（映射成 `onAdReward:…`，`AtInterstitialAdapter.m:146-152`）与开屏（忽略，`AtSplashAdapter.m:193-196`）消费。Native 的做法 = 新增可选 `onAdRevenue:`，**不改动**既有类型的映射，不新建独立统计链路 |

`FlameAdRevenueInfo` 草案字段（类型依据官方回调信息表，真机日志复核后定稿）：`placementId`（Flame 广告位 ID）、`networkFirmId`（int）、`networkName`（头文件 key，官方表未列）、`adFormat`（"Native"）、`impressionId`（`id`，每次展示唯一）、`revenue`（`publisher_revenue`，官方类型 double；建议对外用 `NSDecimalNumber` 或字符串以保留精度）、`currency`（String）、`precision`（String：`publisher_defined` / `estimated` / `exact` / `ecpm_api`）。`scenario_id` 官方注明"仅激励视频和插屏广告支持"，故不设 `scene` 字段。

### 17.4 广告平台合规

#### 17.4.1 通用规则（官方明文，适用于全部平台）

| 项 | 要求 |
|---|---|
| 必须获取 mediaView | "请执行上述获取 mediaView 操作，是否有返回值由广告平台确定"；未调用会触发 SDK 警告并进入"自动兜底渲染" |
| 必须调用绑定 | 未调用 `loadPrepareInfo` 同样触发"自动兜底渲染" |
| 广告平台 Logo | SDK 自 6.2.95 起在自渲染广告视图内添加 logo；**官方建议不要隐藏**（可能违反平台规范、影响收益）；位置由 `preferredAdLogoPosition` / `config.logoViewFrame` / 渲染后调整 `nativeADView.logoImageView` 控制；素材含 `logoUrl`/`logo` 时宿主也可自行布局。官方 UI 表对 `logoUrl`/`logo` 的接入建议：新版"**必选**"（旧版"需要渲染"） |
| **广告字样与广告来源标识** | 《隐私合规指南》（2026-10-30 更新版）："开发者使用自渲染方式展示广告时，请务必保证广告中有明确的**广告字样**和**广告来源标识**"；"应当清晰标明 Taku 广告来源" |
| **一键关闭** | 同上："开发者使用自渲染方式展示广告时，请务必保证具备**广告关闭选项**且保证**一键关闭**……开发者需要在收到相关回调时主动移除广告" → 宿主必须提供并绑定关闭按钮，并在 `onAdClosed` 后移除广告；**Flame 侧强制校验：缺 `dislikeButton` 时拒绝绑定（`14002`）** |
| **不得改变交互语义** | 同上：不得"重叠展示广告、更改广告元素、**调整点击热区范围**、**配置虚假按钮**等可能影响用户体验、诱导用户点击的所有违规行为" |
| 素材缺失 | 平台不一定返回全部素材，取值可能为空；以是否收到展示成功回调判断展示是否有效 |
| 点击注册 | 不要注册父视图与关闭按钮；mediaView 通常不注册 |
| 视频播完遮罩 | 部分平台视频播完后 mediaView 内出现遮罩层，可能造成拉伸，平台不支持调整其位置与大小 |
| 渲染要求因平台而异 | 官方："不同平台渲染要求不同，需确保所有广告平台均能正常填充、展示并触发 didShowNativeAdInAdView 回调" |

#### 17.4.2 逐平台核查（仅穿山甲有官方明文，其余为"官方未单列 + 待逐源核验"）

| 平台 | 必须展示的素材 | 广告标识 / Logo | CTA / 广告主 | 主图与视频 | 点击区域 | 关闭按钮 | 证据状态 |
|---|---|---|---|---|---|---|---|
| 穿山甲（含 TTAdapter_Mix 单接；GroMore 内的穿山甲源同理待核验） | **`titleLabel` 或 `textLabel` 必须渲染**；**至少一张图片（icon / mainImage / mediaView）** | **AdLogo 一定要显示** | 官方 UI 表：可选 | 至少一张 | 叶子视图；不含父视图/关闭按钮 | 经 `prepareInfo.dislikeButton` 绑定 | **官方明文**（§B.6） |
| 腾讯优量汇 GDT | 官方注意事项页未单列；通用规则 | 同上 | 通用规则 | **图片/视频广告都会返回 mediaView**（主文档旧修订版注释；新修订版已删除该句） | 通用规则 | 同上 | 待逐源核验 |
| 快手 | 官方：Taku ≥6.2.95 支持快手"自渲染直播广告"，需在 Taku 后台把原生广告位选为"信息流-自渲染" | 通用规则 | 通用规则 | 通用规则 | 通用规则 | 同上 | 官方有自渲染说明，但无素材要求明细 → 待逐源核验 |
| Taku ADX | 官方：后台"原生类型可选'模板'和'自渲染'"；"自渲染：将广告内容交给开发者，由开发者自行进行布局" | 通用规则 | 通用规则 | 通用规则 | 通用规则 | 同上 | 同上 |
| GroMore、百度、美数、ZY（章鱼）、Funlink、倍子、Sigmob、AdGain | 官方注意事项页未单列；仅有通用规则（百度 / Sigmob / 章鱼 / 倍孜 / 美数 / 泛连在官方文档中只有广告类型映射） | 同上 | 通用规则 | 通用规则 | 通用规则 | 同上 | **待逐源核验**（S4）；百度另有行为激励类回调（`didActReward…`），与本专项无关 |
| GroMore、AdGain | **官方文档中均未找到**对应平台页 | — | — | — | — | — | 无官方资料；仅有通用规则，待逐源核验 |
| FSUnion（飞梭） | 无官方资料 | — | — | — | — | — | **UNKNOWN**（需厂商确认） |

> 说明：不能拿穿山甲一家的规则代替所有平台。SDK 层能强制执行的是**通用规则**（必须取 mediaView、必须绑定、提供 logo、过滤非法点击注册）；各平台的素材展示要求由平台判定，并通过"是否回调展示成功"体现——因此 `onAdShow` 是宿主判断其样式是否合规的唯一可靠信号，须在接入文档中重点说明。

#### 17.4.3 ATT、隐私与上架配置

| 项 | 现状 | 本专项影响 |
|---|---|---|
| ATT / IDFA | Flame 源码零相关代码；ATT 授权弹窗与时机由宿主负责。官方要求 ATT 申请在 `applicationDidBecomeActive` 之后、SDK 初始化在用户同意隐私政策之后且不得放在启动路径。Taku 初始化接口 `startWithAppID:appKey:error:` 不以 ATT 为前置条件。限制上报字段的接口 `-[ATAPI setDeniedUploadInfoArray:]` 在 6.5.84 已标 `DEPRECATED`，应使用 `-[ATSDKGlobalSetting setDeniedUploadInfoArray:]`（官方隐私页仍写旧写法） | 无新增要求 |
| Flame TK 侧既有合规风险 | `FlameTKProvider.m:76-78` 在 Release 包也无条件开启 Taku 日志与集成环境检测，与官方"禁止带入 Release 包"的要求不符（既有问题，非本专项引入；见决策项 D8） | 本专项不扩大该风险；是否顺带修复由负责人决定 |
| Privacy Manifest | AnyThinkSDK 6.5.84 自带 `PrivacyInfo.xcprivacy`；**Flame framework 自身没有隐私清单**（既有债务，doc13:317） | 无新增数据采集；本专项不读取任何新设备数据 |
| SKAdNetwork | 宿主 `Info.plist` 配置（Demo 已配 119 项，doc29）；官方提供各平台 SKAdNetwork 获取页 | 无新增广告平台 → 无新增 ID |
| ATS | 官方 FAQ：图片/视频显示不出来时需 `NSAllowsArbitraryLoads`（宿主配置） | 素材 URL 由 SDK/图片加载器访问，沿用宿主现有配置 |

---

## 18. 包体影响评估

### 18.1 六种情形

| # | 情形 | 是否需要 | 包体影响 | 依据 |
|---|---|---|---|---|
| 1 | 完全复用当前 SDK 及 Adapter | **是（本专项即此情形）** | 0 | Native 能力已在 Core 6.5.84 与现有 Adapter 内 |
| 2 | 仅新增 Native 相关业务代码（Flame 胶水） | 是 | **ESTIMATE**：静态归档约 +130~190 KB（见 18.3）；宿主 IPA 实际增量预计更低，**待 S5 实测** | §15 |
| 3 | 增加 Native SDK 模块 | 否 | 0（6.5.84 的 Native 能力在 Core 内，无独立 Native 模块/子 pod） | `AnyThinkSDK.h:59-67` |
| 4 | 增加第三方广告平台 Adapter | 否 | 0 | §5 |
| 5 | 升级 Taku SDK | 否 | 0。若未来升级 Core：`NOT_EVALUATED`（不属于本专项） | §4 |
| 6 | 增加新的图片加载或缓存依赖 | 否 | 0（复用 Taku 自带 `ATImageLoader`；宿主自行加载图片属于宿主选择） | `ATImageLoader.h:15-68` |

### 18.2 现有构建产物实测（`artifact-size-baseline.txt`）

| 产物 | 切片 | 实测大小 | 性质 |
|---|---|---|---|
| Flame TK 归档（1.1.1，根目录） | `ios-arm64` | 932,864 B（SHA-256 `fda790932f0b7f31…`，28 个目标文件 + SYMDEF，全部 `minos 13.0` / `sdk 26.0`） | **实测**（已发布字节） |
| Flame TK 归档 | `ios-x86_64-simulator` | 927,048 B（`bc466231f28174f7…`） | 实测 |
| Flame TB 归档（1.1.1，`tb/`） | `ios-arm64` / `ios-x86_64-simulator` | 972,464 B（`bfbd044e56111024…`）/ 974,560 B（`795d4e6f0374966c…`） | 实测 |
| Flame 资源包 | — | 无（framework 仅二进制 + 10 个公共头 + modulemap + Info.plist，无 bundle） | 实测 |
| AnyThinkSDK（TK Core） | `ios-arm64` | 3,777,624 B，动态 dylib | 实测（原始体积，已在线上包内） |
| 11 个 Taku Adapter | `ios-arm64` | 276,912 ~ 861,592 B/个，静态归档 | 实测（原始体积） |
| Network SDK（BUAdSDK、GDTMobSDK、KSAdSDK、BaiduMobAdSDK、MSAdSDK、Octopus、BeiZi、Funlink、Smartdigimkt、WindSDK 等） | `ios-arm64` | 量级参考：BUAdSDK 164.4 MB（未剥离的原始动态库文件）、WindSDK 50.3 MB、BaiduMobAdSDK 47.8 MB、BeiZi 30.6 MB、KSAdSDK 30.0 MB……**原始文件体积，非贡献体积** | 实测但仅作量级参考（§F 注意事项） |

四个口径必须区分：

| 口径 | 本专项状态 |
|---|---|
| 第三方 SDK 原始体积 | 已测（见上表），**不随本专项变化** |
| 最终参与链接的实际体积 | `NOT_RUN`（需宿主 Link Map，S5 执行） |
| SDK 发布包体积（xcframework） | 当前 TK 932,864 B（arm64）；预计增长见 18.3 |
| 宿主 App 最终包体增量 | `NOT_RUN`。现有唯一实测参照为五源精简闭包 I2：TK ΔTOTAL = 29,416,834 B（门槛 30,000,000 B，**余量仅 583,166 B**） |

### 18.3 胶水增长估算依据（**ESTIMATE，非实测**）

以已发布 TK 归档中同类成员的实测大小为基准：

| 新增/增长成员 | 参照成员（实测） | 估算 |
|---|---|---|
| `FlameNativeAdMaterial.o` | `FlameBannerAdMaterial.o` 24,968 B（14 属性） | ≈ 25~30 KB |
| `FlameNativeAdRenderSlots.o` | `FlameBannerAdRenderSlots.o` 16,384 B（6 属性） | ≈ 18~22 KB（约 14 属性） |
| `FlameAdRevenueInfo.o` | 介于上述两者之间 | ≈ 18~25 KB |
| `AtNativeSelfRenderBinder.o` | 介于 `AtNativeSelfRenderView.o` 46,344 B 与 `AtBannerAdapter.o` 89,104 B 之间 | ≈ 50~90 KB |
| `AtNativeAdapter.o` / `FlameNativeAdImpl.o` / `FlameSdk.o` 增长 | 现有 88,416 / 30,816 / 90,784 B | ≈ +20~40 KB（合计） |
| **合计** | | **≈ +130~190 KB**（未剥离的静态归档口径） |

说明：静态归档成员含 ObjC 元数据与调试信息，链接、剥离、压缩后的 IPA 增量通常明显低于该值；但在拿到 S5 实测前，**不得对外引用任何"实际增量"数字**。五源精简线余量 583,166 B，估算增长在余量之内，但必须实测确认。

---

## 19. 性能影响评估

| 关注点 | 分析 | 验收方式（S4/S5） |
|---|---|---|
| 图片下载与缓存 | Flame 侧只填充宿主传入的 `iconImageView` / `mainImageView`，走 Taku `ATImageLoader`（自带缓存，Adapter 加载物料时通常已预热），不重复下载 | 抓包/日志确认无重复请求 |
| 大图解码 | 主图解码由图片加载回调触发；建议在后台线程预解码后再回主线程赋值（S2 实现），避免列表滚动时主线程解码 | Time Profiler 对比接入前后 |
| 视频播放器资源 | 媒体视图由 SDK 管理；`destroyNative` 是释放前提 | 视频实例计数（dealloc 日志）在 cell 复用后归零 |
| Native Offer 持有周期 | "晚消费"把未渲染 offer 的持有窗口压到最小；`unbind/destroy` 必释放 | 滚动 100 条后持有 offer 数 = 可见 cell 数 |
| UIView 层级 | 结构：宿主容器 → `embededAdView` → 宿主 `adRootView`（+ SDK 受管视图）。比现有内置样式多 0~1 层 | 层级 dump 对比 |
| 主线程布局及渲染 | `prepareMaterial` / `bind` 均在主线程同步执行，内部无耗时 IO（图片异步） | 单次 bind 耗时打点（目标 < 5 ms，S2 设基线） |
| 信息流滚动性能 | 每 cell 一个实例；`prepareForReuse` 解绑。风险点：未解绑导致实例累积 | 滚动帧率对比 + 实例计数 |
| 多广告并发 | 同屏多实例各自持有 offer；无全局锁 | 3 实例同屏压测 |
| 页面退出后的资源回收 | 依赖宿主正确调用 `unbindMaterial` / `destroy`；文档明确要求 | 退出页面后内存回落 |
| 广告关闭后的内存释放 | 同上，另加 `destroyNative` | 关闭前后内存对比 |
| 循环引用风险 | 新增闭包一律 `weak self`；`slots` 只在 bind 期间使用不长期持有 | 审查 + deinit 日志 |
| SDK delegate 生命周期 | `ATNativeADView.delegate` / `config.delegate` 为 weak；适配器由 Impl 强持有 | 销毁后无野指针回调（generation 守卫） |
| 低内存场景 | 收到内存警告时宿主可对不可见 cell 调 `unbindMaterial` | 模拟内存警告 |

---

## 20. 双线兼容性影响

| 维度 | 影响 | 控制措施 |
|---|---|---|
| 公共头 | TK、TB 产物都新增 4 个公共头（3 个值对象 + 1 个协议）与 2 个类方法；既有 10 个头的既有声明零修改 | S5 对既有头做 `git diff` 审计（只允许新增） |
| 公共广告类型枚举 | 不新增广告类型枚举；仅新增 `FlameNativeAdInteractionType` | — |
| 公共广告管理器 / 配置模型 / 事件接口 | `FlameSdk` 新增 2 个类方法；配置模型不变；`FlameNativeListener` 追加 `@optional` | 回归既有五类广告 |
| TK 专用适配层 | `AtNativeAdapter` 扩展 + 新增 `AtNativeSelfRenderBinder` | TK 全量回归 |
| TB 专用适配层 | **零逻辑改动**；仅 `FlameTBProvider` 增加 1 个工厂方法 | TB 全量回归 + 新能力返回 14003 验证 |
| SDK 对外接口 | 纯增量 | API 兼容审计 |
| 打包脚本 | 断言清单补充新类 | 双线构建 |
| 公共资源文件 | 无 | — |
| Android / 服务端协议 | 无 | — |
| 版本 | TK/TB 同版本原子发布（MANDATORY）；新增公开 API → 建议 minor 升级 | S5/S6 |

**TB 不受影响的证明口径（S5）**：TB 归档对侧符号断言为 0；TB 五类广告真机回归 PASS；`createSelfRenderNativeAd` 在 TB 返回 nil 且同步回调 `14003`；TB 既有 Native `showInContainer:` 行为与 1.1.1 一致。

---

## 21. Android、服务端及后台联动影响

| 模块 | 是否需要联动 | 原因 / 范围 |
|---|---|---|
| 服务端（`/api/v1/sdk/init`） | **否** | 客户端契约（`pt / aId / aKey / pIds / cv`）无需变化；无广告类型字段 |
| 管理后台（广告位配置） | **仅运营配置，非契约变更** | 为宿主自渲染准备 Taku 原生广告位映射（建议只挂自渲染类型广告源）；Taku 后台需保证"广告源类型与各平台后台代码位类型一致" |
| Taku 后台 | 是（配置） | 原生广告位 + 广告源类型；收益回调是否开启（§17.3） |
| Android SDK | **否** | Android TK Native 当前仅模板；无自渲染契约可对齐。未来若 Android 实现自渲染，可沿用 iOS 的"素材 + 插槽"契约命名 |
| 客户端老版本 | 否 | 服务端不下发广告类型，老客户端无感 |

---

## 22. 后续分阶段开发计划（IOS-NATIVE-S1 ~ S6）

相对任务书建议，按调研结果做了 4 处调整：① S1 入口增加"接口评审"（§14 草案定稿后才开工）；② S2 内嵌"真机技术验证"，因为有多项 SDK 行为只能靠真机确认（见 22.1）；③ S1 的单元测试需先补测试基础设施（本仓目前只有模板用例）；④ S5 的包体验收把"五源精简线余量 583,166 B"列为硬核对项。

### 22.1 只能靠真机确认的技术点（S2 首轮完成，结论回填设计）

| # | 待验证点 | 为什么文档/头文件无法回答 |
|---|---|---|
| V1 | 不绑定文本标签（宿主自行按素材渲染文字）时，各平台是否仍正常曝光/点击 | 官方示例总是绑定 `titleLabel/textLabel/ctaLabel`，未说明不绑定的后果 |
| V2 | `mediaView` 是否需要加入点击注册 | **已由官方注意事项回答：不需要**（"通常有视频内容时无需绑定 mediaView 到点击事件，部分平台甚至不允许添加"）。注意官方主文档的完整示例仍把 mediaView 放进了点击数组，属文档间不一致 → 实现按注意事项页（不注册），真机复核点击是否正常 |
| V3 | 曝光判定条件：广告视图挂载但未进入可视区是否回调 `didShowNativeAdInAdView` | 官方注释仅说明该回调触发时"原生视图已经 didMoveToWindow"，未说明是否要求可见比例 |
| V4 | logo 的实际呈现：哪些素材带 `logoUrl`/`logo`（此时宿主可自定义位置）；其余素材 SDK 自行添加的 logo 在各平台的尺寸与位置是否符合预期 | 官方已明确 SDK 自 6.2.95 起会添加 logo，且"部分广告平台无法进行精确设置" |
| V5 | `getNativeValidAdsForPlacementID:` 返回字典的字段 | 头文件只声明类型为 `NSArray<NSDictionary *>` |
| V6 | 收益回调 `extra` 各 key 的值类型已在官方回调信息表给出（`publisher_revenue` double / `currency` String / `precision` String 等）；**仍需真机确认**：国内平台实际币种、是否需后台开关、相对 `didShow` 的触发先后、是否可能重复 | 官方对触发时机与后台开关未作说明（`official-docs-taku.md` §D.4） |
| V7 | `kATExtraInfoNativeAdTypeKey=@2` 对 GDT 返回自渲染物料的效果 | 头文件注释仅一句说明 |
| V8 | 同一 offer 重复渲染是否可行 | 官方未说明（设计上按不可行处理） |
| V9 | `adRootView` 被纳入 `embededAdView` 后，Auto Layout 宿主的高度自适应是否正常 | 涉及 SDK 内部视图嵌套方式 |

### 22.2 阶段计划

| 阶段 | 范围 | 交付物 | 出口门禁 |
|---|---|---|---|
| **IOS-NATIVE-S1 接口契约与底层原生广告能力** | 冻结 Native 自渲染接口（§14 定稿）；落实 TK/TB 兼容策略；实现 `prepareMaterial`（取 offer、素材快照、持有与释放）；`FlameNativeAdImpl` 状态机与 generation 守卫；`onAdLoaded` 去重；错误码常量；补 XCTest（状态机 + 伪适配器） | 接口定稿文档；源码；单测；双线构建通过（断言清单已补） | 接口评审通过；`tk-static` + `tb-static` 构建与符号断言通过；单测通过；TB 新工厂返回 14003 |
| **IOS-NATIVE-S2 原生自渲染核心链路** | `AtNativeSelfRenderBinder`（插槽翻译、点击注册、受管视图挂载、配置组装、图片填充）；`destroyNative`；`adView` 归属校验；曝光/点击/关闭/视频/落地页事件转发；模板兜底；完成 22.1 V1~V9；Demo 基础展示入口（单条 + 信息流） | 源码；V1~V9 结论回填本报告或新文档；Demo 页面 | 至少 1 个平台的自渲染物料完成"加载→素材→绑定→SDK 曝光回调→点击→关闭→销毁"全链路；`destroyNative` 后资源释放有日志证据 |
| **IOS-NATIVE-S3 宿主接入与完整业务事件** | 收益回调（`FlameAdRevenueInfo`）；误用防护；§16.8 异常场景逐项实现与自测；多实例；宿主接入文档（对接说明新增章节 + 示例） | 源码；文档；示例代码 | §16.8 每项有对应实现与验证记录；文档经编译器校验的示例代码 |
| **IOS-NATIVE-S4 真机验证与平台兼容性测试** | 使用合规测试广告位；逐源验证自渲染物料：图片类、视频类、多图；SDK 曝光回调；允许范围内的测试点击与跳转；收益回调；多实例；关闭与销毁；内存释放；现有广告类型不受影响 | 逐源验证矩阵（通过/失败/未命中） | 计划内每个平台有明确结论；未命中源标 `PENDING`；**无真实测试广告或环境时整阶段标 `BLOCKED`，不得以 Mock 替代** |
| **IOS-NATIVE-S5 双线回归及包体验收** | TK/TB 完整构建与打包；对外 API 向后兼容审计；存量五类广告回归；广告配置兼容；包体增量实测（IPA 对比 + Link Map，含五源精简线余量核对）；内存与资源释放；交付文档与验收报告 | RC 候选产物；验收报告 | 双线构建 + 隔离断言通过；API 审计只有新增；回归全过；包体增量实测在阈值内；版本号双线一致 |
| **IOS-NATIVE-S6 正式双线分支合并及交付** | 仅在前述阶段全部通过并获得最终合并批准后执行 | 合并提交；交付报告 | 任务书第十四节第 10 款全部条件满足 |

### 22.3 各阶段的硬边界

- 全程在 `feature/ios-taku-native-self-render` 内开发；不直接改 `release/ios-dual-line`；不 force push；不整体合入其他 SDK 升级分支。
- 不升级 Taku SDK、不新增 Adapter、不新增图片库、不改 TB 适配器逻辑、不改服务端/后台/Android。
- 任何对既有 `showInContainer:` 行为的改动都必须单列并经 §23 决策项批准。

---

## 23. 待确认事项及阻塞项

仅列出确实需要项目负责人、厂商或外部环境决定的事项；可通过源码与官方资料确认的已在正文回答。

### 23.1 需要项目负责人决策

| # | 事项 | 现状 / 选项 | 建议 |
|---|---|---|---|
| D1 | 新自渲染路径中"视频播完""落地页关闭"的回调语义 | 既有 `showInContainer:` 把两者都当作 `onAdClosed` 并移除广告（`AtNativeAdapter.m:522-539`；Android 文档注明与 iOS 对齐）；Taku 官方 Demo 两者都只打日志不移除 | 自渲染物料：视频播完只回调 `onAdVideoEnd`、落地页关闭只回调 `onAdDetailClosed`，**不触发 `onAdClosed`**；模板物料保持既有契约。既有 `showInContainer:` 不变 |
| D2 | 既有 `showInContainer:` 路径的已知问题是否顺带修复 | ① 销毁时未调用 `destroyNative`（`AtNativeAdapter.m:469-487`）；② `didCloseDetailInAdView` 触发 `onAdClosed` + 移除；③ 展示时会清空容器内全部子视图（`AtNativeAdapter.m:288`）；④ TK 回调未做 `adView` 归属校验 | 仅把 ①（资源释放）与 ④（归属校验，属无行为变化的加固）纳入本专项并回归；②③ 属已发布行为，单独走缺陷流程 |
| D3 | TB 线是否实现宿主自渲染 | 当前建议：TB 明确返回 `14003`（零逻辑改动） | 维持 14003；ToBid 侧具备 `WindMillNativeAdView` 等基础能力，可作为后续独立专项 |
| D4 | 收益是否需要 SDK → Flame 服务端上报 | Flame 现无任何收益上报通道；Taku 收益当前仅停在平台侧 | 本专项只做"透传平台收益回调"，不新增上报链路；如需上报另立服务端需求 |
| D5 | 是否默认对 GDT 请求自渲染类型（`kATExtraInfoNativeAdTypeKey=@2`） | 取决于 V7 真机结果与后台代码位类型 | V2 结论出来后再定 |
| D6 | 版本号与发布线 | 新增公开 API → 建议 minor 升级（如 `1.2.0`），TK/TB 同版本原子发布；精简维护线 `1.1.1.small.x` 是否同步需决定 | 主线 `1.2.0`；精简线默认不同步 |
| D7 | `upgrade/ios-taku-6.5.84` 上 3 个未推送的 docs-only 提交（doc34/35/36）是否 cherry-pick 进基线 | 与本专项无关，但 doc36 是 Native Current+Next 的运行证据 | 由负责人裁决；本专项只读引用，不合入 |
| D8 | `FlameTKProvider` 在 Release 包无条件开启 Taku 日志与集成检测（`FlameTKProvider.m:76-78`），违反官方"禁止带入 Release 包"的要求 | 既有合规债务，非本专项引入；修复方式简单（仅 Debug 构建/`setDebug:YES` 时开启），但属已发布行为变更 | 建议单独立缺陷修复；若负责人同意可随本专项 S1 一并修（需回归 TK 初始化） |

### 23.2 需要外部环境 / 厂商支持

| # | 事项 | 影响 |
|---|---|---|
| E1 | **后台运营需准备 Taku 原生"自渲染"测试广告位**（建议只挂自渲染类型广告源），并保证各平台后台代码位类型与 Taku 后台广告源类型一致 | 缺失则 S4 整阶段 `BLOCKED` |
| E2 | 逐源"原生自渲染"真实物料能力（穿山甲单接 / GroMore / GDT / 百度 / 快手 / 美数 / ZY / Funlink / 倍子 / Sigmob / ADX / AdGain / FSUnion）需真机逐源验证；基线内 TK Native 真机记录只覆盖 GroMore（且为模板物料） | 未命中源统一标 `PENDING`，不阻塞其余源 |
| E3 | FSUnion（飞梭）在 Taku 侧的接入方式与 Native 自渲染支持 | 二进制内未见 Adapter 类，无法从产物证实 → 需厂商确认 |
| E4 | 收益回调是否需在 Taku 后台开启、币种口径 | 影响 `FlameAdRevenueInfo` 字段定义（V6） |
| E5 | S4 真机环境：可用测试机 + 有效签名（历史出现过描述文件失效，需在 Xcode 重新登录） | 影响排期，不影响设计 |
| E6 | Taku"SDK 下载中心"需登录（官方 SKAdNetwork IDs、各 Adapter 配套版本表均在此）；官方文档对 GroMore / AdGain / FSUnion 无对应页面 | 无法从公开渠道核实这三家的官方配套关系；沿用现有版本不动 |

### 23.3 披露项（不构成阻塞，但验收方应知悉）

| # | 披露 |
|---|---|
| R1 | 官方文档 JDKIwh 所列 Demo 类名（`ATNativeSelfRenderViewController` 等）与官方仓库现状不一致：这些类只存在于 2024-09 的历史提交（SDK 6.3.75），当前 `main`（SDK 6.5.82）已重构为 `SelfRenderVC` / `FeedSelfRenderVC`。本报告两种来源都标注了代际 |
| R2 | 官方 Demo 使用 SDK **6.5.82**，本项目为 **6.5.84**；实现依据以 Pods 内 6.5.84 头文件为准 |
| R3 | doc39:94 引用的 TB Native 日志串在 TB 源码中不存在（见 §6 注） |
| R4 | TK "非模板物料 Native"在基线内文档缺逐行真机日志引用（运行旁证 doc36 位于未合入分支） |
| R5 | 仓库有 5 条历史 `prunable` worktree 记录（`/private/tmp/*`），未处置 |
| R6 | `Podfile` 声明 `ToBid-iOS 5.10.3`，而本地 `Podfile.lock`（未跟踪、10-27 生成）仍是 5.10.1——本地构建残留，构建脚本每次会重建，不影响发布；仅提示本地环境需 `pod install` 后再构建 |
| R7 | 包体增长为 **ESTIMATE**；宿主 IPA 实际增量 `NOT_RUN` |
| R8 | 官方主文档（JDKIwh）与《自渲染广告注意事项》（5TawUxxP）**各有两个修订版**（缓存版 vs 直连最新版，修改时间与措辞不同，关键结论一致）。本报告两版都引用并标注；详见 `official-docs-taku.md` §D.0 |
| R9 | 《自渲染广告注意事项》页面**不完整**：仅给出穿山甲一例，没有其余平台的素材要求；官方也**没有**各平台 Native 自渲染/模板支持矩阵。因此 §17.4.2 除穿山甲外均为"待逐源核验" |
| R10 | 官方文档与 6.5.84 头文件存在出入（文档列了 6.5.84 没有的 `setBaiduTemplateRenderingAttribute:`；排查指引里的 `rendererWithNativeAdView:selfRenderView:adInfo:` 不存在；隐私页的 `ATAPI.setDeniedUploadInfoArray:` 已废弃）。**实现一律以头文件为准** |
| R11 | 6.5.84 已落后 6.5.x 线 4 个版本，且存在 6.6.x 线；官方无公开 changelog → 6.5.84 之后的变更无从评估。本专项按约束不升级，升级与否属独立决策 |
| R12 | 官方 Demo 代码自身有瑕疵（`SelfRenderVC` 的 `self.selfRenderView` 从未赋值导致 `destory` 不生效；`AdCell` 替换时不调 `destroyNative`），不可逐行照搬 |
| R13 | 官方文档子代理运行期间，工具自动把 3 份过大的命令输出暂存到系统临时目录（`/var/folders/…/T/zcode-bash-…/call_*-stdout.log`）。属工具托管的系统临时文件，非本项目资产，未手动清理 |

---

## 24. Git 变更摘要

| 项 | 内容 |
|---|---|
| 分支 | `feature/ios-taku-native-self-render`（自 `release/ios-dual-line` @ `bf29abc` 创建，已推送 `origin`） |
| 本阶段新增文件 | 本报告；`docs/knowledge/flame_sdk_ios/evidence/ios-native-s0/` 下证据文件；`docs/knowledge/flame_sdk_ios/00_INDEX.md` 追加一行索引 |
| 源码 / Podfile / Podfile.lock / pbxproj / podspec / 构建脚本 | **零修改**（`git diff --stat` 仅含 `docs/` 下文件） |
| 既有二进制产物 | 未重建、未改动（根目录与 `tb/` 下 xcframework 保持 1.1.1 字节） |
| 提交 | 本报告与证据以单个 `docs(ios): …` 提交进入专项分支；commit hash 见阶段最终回复与收口报告（文档内无法自含其所在提交的 hash） |
| 正式基线 | `release/ios-dual-line` 未被触碰，本地/远端仍为 `bf29abc` |
| 临时资产 | 未创建任何仓外临时目录（未建 worktree、未建 scratch/cache/evidence 目录） |
| 其他仓库 | `adsurge-ios-demo`（`demo/native-feed-preload-smooth` @ `b790de7`，有 1 项未跟踪 `p1logs/`）与 `flame-android-sdk`（`master` @ `0f95984`）**仅只读**，未改动 |

---

## 25. 可复核的源码及官方文档证据

### 25.1 仓内证据文件（`docs/knowledge/flame_sdk_ios/evidence/ios-native-s0/`）

| 文件 | 内容 |
|---|---|
| `phase0-git-state.txt` | Phase 0 全部 Git 只读检查输出、基线三方一致性、分支创建与远端状态 |
| `sdk-6.5.84-native-headers.txt` | AnyThinkiOS 6.5.84 版本证据链、20 个 Native 相关头文件 SHA-256、关键 API 行号 |
| `tk-adapter-native-symbols.txt` | 13 源 Adapter 的 podspec 依赖、arm64 二进制大小、格式适配类清单、Native 类清单、字符串扫描（含不具区分度的说明） |
| `artifact-size-baseline.txt` | 已发布双线 xcframework 大小/哈希/minOS、归档成员大小、第三方原始体积、I2 实测参照与注意事项 |
| `official-demo-taku-ios.md` | 官方 Demo 仓库新旧两代结构差异与逐字关键代码 |
| `official-docs-taku.md` | 官方帮助中心各页面的访问状态与逐字摘录 |

### 25.2 关键源码定位

| 主题 | 路径 |
|---|---|
| Native 公开协议 | `flame_sdk_ios/ads/nativate/FlameNativeAd.h:13-103` |
| Native Impl | `flame_sdk_ios/ads/nativate/FlameNativeAdImpl.m:19-99` |
| TK Native 适配器 | `flame_sdk_ios/adapter/tk/AtNativeAdapter.m:31-558` |
| TK 内置自渲染视图 | `flame_sdk_ios/adapter/tk/AtNativeSelfRenderView.m:13-204` |
| Banner 自渲染先例（公开契约） | `flame_sdk_ios/ads/banner/FlameBannerAd.h:19-74`、`FlameBannerAdMaterial.h:12-33`、`FlameBannerAdRenderSlots.h:12-21` |
| Banner 自渲染先例（TK 实现） | `flame_sdk_ios/adapter/tk/AtBannerAdapter.m:110-422` |
| TB 降级先例 | `flame_sdk_ios/adapter/tb/TbBannerAdapter.m:55-82, 159-191` |
| TB Native 守卫写法 | `flame_sdk_ios/adapter/tb/TbNativeAdapter.m:302-323, 629-661` |
| 工厂与守卫序列 | `flame_sdk_ios/core/FlameSdk.m:786-842` |
| 服务端契约 | `flame_sdk_ios/core/FlameConfigManager.m:100-356`、`FlameAppEntity.m:20-59` |
| 双线隔离 | `xcFramework_build.sh:98-171, 202-262`；`project.pbxproj:36-57` |
| SDK 头文件 | `Pods/AnyThinkiOS/core/AnyThinkSDK.xcframework/ios-arm64/AnyThinkSDK.framework/Headers/`（被 `.gitignore` 忽略，由 `pod install` 还原） |
| 宿主调用层 | `adsurge-ios-demo/Sources/Ad/NativeAdManager.swift`、`SelfRenderBannerManager.swift`；`adsurge-ios-demo/docs/customer-delivery/native-video-feed-ios/` |
| Android 对照 | `flame-android-sdk/main/src/main/java/com/flame/sdk/adapter/tk/AtNativeAdapter.java:101-134`、`ads/api/FlameNativeAd.java`、`ads/api/FlameNativeListener.java` |

### 25.3 官方资料

| 资料 | 用途 | 访问情况 |
|---|---|---|
| 原生广告（主文档） <https://help.takuad.com/docs/JDKIwh> | 自渲染/模板集成步骤、注意事项入口、销毁流程、场景统计 | 已读全文（页面标注最近修改 2026-04-01） |
| 帮助中心 <https://help.takuad.com/> | 入口 | 可访问 |
| 官方 Demo <https://github.com/TakuMediation/Taku_iOS_Demo> | 自渲染单条/信息流示例、销毁时机、点击注册集合 | 已读 `main` @ `395fbb0` 与历史提交 `335b5044` |
| 自渲染广告注意事项 <https://help.takuad.com/docs/5TawUxxP> | 素材必选/建议项、mediaView 处理、logo、穿山甲硬性要求、高度自适应 | 已读全文（两个修订版）；页面不完整（仅穿山甲一例） |
| iOS 常见问题 <https://help.takuad.com/docs/wLmoer> | 自渲染点击无反应的排查三步 | 已读全文 |
| 回调信息说明 <https://help.takuad.com/docs/pGEB4p> | 收益字段名/类型/精度枚举 | 已取得逐字字段表 |
| 三方收益回传（SDK ≥6.4.12 / <6.4.12） <https://help.takuad.com/docs/rgJOQXRU> | 推荐在收益回调中上报 | 已取得 |
| 隐私合规指南 <https://help.takuad.com/docs/ByIf1V>、集成 <https://help.takuad.com/docs/zODjLF>、隐私政策&数据收集 <https://help.takuad.com/docs/Z3iFdy> | 自渲染合规硬性要求、ATT/初始化时机、日志开关 | 已取得 |
| iOS v6.5.xx SDK 迁移指南 <https://help.takuad.com/docs/1EeNDDyJ> | umbrella 头变更、`nativeAd` 类型变更、`appSize` 类型变更 | 已取得 |
| 广告类型对应关系 <https://help.takuad.com/docs/SfGJi6> 及各平台配置页 | 后台"原生类型"配置、各平台映射 | 已取得；GroMore / AdGain / FSUnion 无页面 |
| 各 API 页（ATAdManager (Native)、ATNativeADDelegate、ATNativeADConfiguration、ATNativeAdOffer、ATNativeADView、ATNativePrepareInfo、ATNativeSelfRenderView） | 与 6.5.84 头文件交叉核对 | 已取得；差异见 `official-docs-taku.md` §D.1 |
| iOS SDK 更新日志 | 版本迁移说明 | **未找到**（官方无公开 changelog） |
| 仓内旧文档副本 `doc/tk_doc/塔库原生广告对接说明.md` | 与当前官方页交叉验证（"获取后消耗一条广告缓存"、销毁流程） | 已读；其 `#import <AnyThinkNative/AnyThinkNative.h>` 为过期写法 |

---

## 26. 验收门禁（G01 ~ G17）

| 编号 | 验收门禁 | 结果 | 证据 |
|---|---|---|---|
| G01 | 正式基线核验 | **PASS** | 基线 = `release/ios-dual-line` @ `bf29abc`，三方一致（§1；`phase0-git-state.txt`） |
| G02 | 独立功能分支 | **PASS** | `feature/ios-taku-native-self-render` 已创建并推送 `origin`，此前本地/远端均不存在 |
| G03 | 工作分支隔离 | **PASS** | 当前检出即专项分支（主检出，未用 worktree；工作区原本 clean） |
| G04 | 原有修改保护 | **PASS** | 主仓 clean；Demo 仓与 Android 仓仅只读；stash 为空；未清理任何遗留目录 |
| G05 | SDK 版本核验 | **PASS** | 6.5.84：lock + 二进制版本串 `UA_6.5.84` + SHA 与缓存一致（§4） |
| G06 | 官方资料核验 | **PASS_WITH_DISCLOSURE** | 主文档、自渲染注意事项、iOS 常见问题、回调信息、收益回传、隐私合规、迁移指南、各 API 页、各平台配置页均已实际访问并留逐字摘录（`official-docs-taku.md`）；Demo 仓库新旧两代已读（`official-demo-taku-ios.md`）。披露：官方无公开 changelog、无各平台自渲染支持矩阵、注意事项页不完整、GroMore/AdGain/FSUnion 无官方页（§23.3 R8~R11） |
| G07 | 广告能力盘点 | **PASS** | §5 / §6 / §7；TK/TB 五类 + 自渲染现状与调用链明确；披露 R3/R4 |
| G08 | Native API 核验 | **PASS** | §9，全部以 6.5.84 头文件行号为证 |
| G09 | 素材及渲染设计 | **PASS** | §10 / §14 / §16；绑定方式与生命周期有明确方案；V1~V9 真机项已列出 |
| G10 | 曝光点击收益设计 | **PASS** | §17；全部接入 SDK 正式回调，无伪造；收益透传方案与既有"无上报通道"现状一致 |
| G11 | 技术方案比较 | **PASS** | §12，推荐方案 C 最小实现，理由基于仓内真实结构 |
| G12 | 包体影响评估 | **PASS（含明确待测项）** | §18：基线为实测值，增量为 ESTIMATE，IPA 实测列为 S5 待测项 |
| G13 | 双线兼容性评估 | **PASS** | §11 / §20：TK 影响在 `At*` 文件内；TB 适配器零逻辑改动、新能力 14003 |
| G14 | 后续开发计划 | **PASS** | §22，S1~S6 可直接实施，出口门禁明确 |
| G15 | 零业务代码修改 | **PASS** | 仅新增 `docs/` 下文件；源码/依赖/工程零修改（§24） |
| G16 | 正式基线保护 | **PASS** | 未向 `release/ios-dual-line` 合入任何内容；基线三方仍为 `bf29abc` |
| G17 | 调研报告 | **PASS_WITH_DISCLOSURE** | 本报告；披露项见 §23.3；所有结论附路径/行号/URL；未执行项均标 `NOT_RUN` / `ESTIMATE` / `待核验` |

**总体结论：PASS_WITH_DISCLOSURE** —— 无 FAIL 项；G06/G17 带披露；真实逐源能力与包体增量属后续阶段的实测项，不在 S0 伪造结论。

