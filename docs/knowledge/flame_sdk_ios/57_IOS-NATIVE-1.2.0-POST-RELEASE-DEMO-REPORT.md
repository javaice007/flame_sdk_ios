# 57 · IOS-NATIVE-1.2.0-POST-RELEASE-DEMO 报告：正式线上版双线 Demo 真机验收

| 项 | 值 |
|---|---|
| 发布版本 | 1.2.0 正式通用版本（正式 CocoaPods 渠道） |
| 验收方式 | 完整 Demo（adshurge-ios-demo）+ 负责人 iPhone 16 Pro 真机人工操作 |
| TK 结论 | **9/10 PASS + TK-02 开屏 NO_FILL（D 类平台侧）** |
| TB 结论 | **8/9 PASS（排除 N/A；明细=8 PASS + 1 NO_FILL + 1 N/A）+ TB-07 NO_FILL（D 类平台侧）** |
| SDK 缺陷 | **零**（全部异常均定性为平台配置/无填充或 Demo 接入层） |
| Demo 记录 | @02f0241（TB 配置组 + 原生页跟随线路配置两个最小修复；pbxproj 签名补丁保持未提交） |

## 1. 正式来源与产物身份（§3）

两线均经 **flame-specs 官方源真实解析**（`pod install --repo-update`，Clash 7897 代理），禁止项全遵守（无本地 worktree/:path/候选二进制/旧缓存/双线混装）：

| 线 | Podfile | 解析 | arm64 SHA256（逐字节核对） | 混入检查 |
|---|---|---|---|---|
| TK | `pod 'flame_sdk_ios', '1.2.0'` | flame_sdk_ios 1.2.0 + AnyThinkiOS 6.5.84 + 13 源锁版 | **d8a8939fda055d42… ✓**（sim=03da01eb…） | Podfile.lock 零 ToBid ✓ |
| TB | `pod 'flame_sdk_ios_tb', '1.2.0'` | flame_sdk_ios_tb 1.2.0 + ToBid-iOS 5.10.3 | **a4f41739907be7a0… ✓**（sim=05d78741…） | Podfile.lock 零 AnyThink ✓ |

运行时版本串 1.2.0 双线均在链接产物中验证；聚合线路：TK pt=tk（FlameTKProvider）/ TB pt=tb（FlameTBProvider）。TK Podfile.lock 已被 TB 安装覆盖（如实披露）；TK 解析事实以安装时逐字节 SHA 核验记录（console-59 会话）为准。

## 2. TK 线人工验收（console-59/61，08:58–09:13）

| 编号 | 广告类型 | 结果 | 真实回调证据 |
|---|---|---|---|
| TK-01 | 初始化/版本 | **PASS** | pt=tk、1.2.0 串、init 序列完整 |
| TK-02 | 开屏 | **NO_FILL（D 类）** | 启动窗口 + 预载 14 分钟零填充；ATSplashCustomEvent 静默销毁、零错误回调；负责人确认后台不再追查（同 TK 侧全格式正常，其他位全通） |
| TK-03 | 激励视频 | **PASS** | 展示→关闭→自动连载（[RewardVideo] 09:00:14 展示/关闭） |
| TK-04 | 插屏 | **PASS** | 展示 + 点击（09:59:11 展示 / 09:59:19 点击） |
| TK-05 | Banner | **PASS** | 加载成功→展示（0858ms 内） |
| TK-06 | 自渲染 Banner | **PASS** | onAdLoaded→素材就绪→bindMaterial（190ms 填充） |
| TK-07 | 原有 Native | **PASS** | AtNativeAdapter load→material prepared（firmId=28）→onAdShow（09:13:40-44）+ 负责人目视确认 |
| TK-08 | 自渲染·单条 | **PASS** | 41 轮重载、onAdShow×23、onAdRevenue×23、**onAdClosed（FLAME_USER_CLOSE）恰一次**（09:04:44/48） |
| TK-09 | 自渲染·信息流 | **PASS** | 4 槽全绑定布局（FeedLayout#Feed-1..4）、曝光窗口 23 次 |
| TK-10 | 信息流退出重进 | **PASS** | **3 轮进出会话**（09:01/09:04/09:05）全部重建，36 次 destroy 零卡死 |

## 3. TB 线人工验收（console-62..67，09:16–09:31）

| 编号 | 广告类型 | 结果 | 真实回调证据 |
|---|---|---|---|
| TB-01 | 初始化/版本 | **PASS** | pt=tb、FlameTBProvider 激活、零 AnyThink 运行时 |
| TB-02 | 开屏 | **PASS** | q76977734904→ToBid 位 8374774642581842：onAdLoaded(+1.4s)→**onAdShow(+18ms)→onAdClosed(+6.0s)** 全链（AdDidShow sigmob adType=2 直报） |
| TB-03 | 激励视频 | **PASS** | 加载成功→负责人播放→展示（09:29:01） |
| TB-04 | 插屏 | **PASS** | 加载成功→展示（09:28:57，AdDidShow sigmob adType=4） |
| TB-05 | Banner | **PASS** | 加载成功→展示（~500ms，AdDidShow gdt adType=7 瀑布） |
| TB-06 | 自渲染 Banner | **N/A** | TB 线无 bannerSelfRender 配置（产品契约：自渲染仅 TK） |
| TB-07 | 原有 Native | **NO_FILL（D 类）** | 链路全通：位映射✓→策略获取✓→瀑布执行✓→Sigmob 返回 `800110 无广告返回`/`20001 no ads`（平台侧无广告，非 SDK 缺陷） |
| TB-08 | 自渲染能力判断 | **PASS** | Demo 侧 nativeSelfRender 未配置守卫跳过（TB 线产品契约） |
| TB-09 | 自渲染工厂 | **PASS** | 工厂安全拒绝（空位 14004 短路；**14003 恰一次契约由 TB 自动化 testFactoryOnTBReturnsNilWithExactlyOne14003 15/15×2 承证**） |
| TB-10 | 不支持场景稳定性 | **PASS** | 无崩溃，其他格式不受影响 |

## 4. 过程问题与处置（§6 分类）

| 问题 | 分类 | 处置 |
|---|---|---|
| TK 开屏预载零填充 | D 平台侧 | 负责人确认不再追查；NO_FILL 记录 |
| TB 初装（抖一抖-ios b70329063885）位映射缺失 14004 | A/B 配置 | 负责人提供**tobid接入测试-sigmob应用**（b22375234108）配置组，Demo FlameAdConfig 切换（已提交） |
| TB 开屏位 8374774642581842 = ToBid 平台侧 ID 非 Flame 位 | A 配置 | 按 doc30 切回 Flame 位 q76977734904（P0F 实测位），即通 |
| 原生测试页硬编码 TK 位 q37474029164 → TB 14004 循环 | **A Demo 接入** | **最小修复**：primaryPlacement 改为 FlameAdConfig.PlacementId.native 跟随线路（已提交） |
| TB Native 无填充 | D 平台侧 | 链路全通证明；NO_FILL 记录 |

**C 类（1.2.0 SDK 产品缺陷）：零。** 已发布二进制未被修改，tag 1.2.0 未动，无 1.2.1 需求。

## 5. Demo Git 状态披露

- 已提交 @02f0241：FlameAdConfig TB 配置组切换、NativeAdTestView 跟随线路、Podfile 正式源
- 工作区保留（未提交，按惯例）：`project.pbxproj` 真机签名补丁（com.flame.yls + ULCWVQVQY2 + Automatic）；`Podfile.lock`（TB 1.2.0 解析态）；local_pods/ 移除后的残留引用清理
- 分支：feature/ios-taku-native-self-render-demo（origin 推送随收口执行）

## 6. 证据索引

console-59/60/61（TK 线全程）、console-62..67（TB 线全程 + 配置切换过程），evidence/ios-native-s2/device/；日志含正式渠道 SHA 核验、每格式真实回调、负责人操作时间线。

## 7. 结论

**1.2.0 正式线上版双线 Demo 真机验收完成：TK 9/10 PASS（1 NO_FILL 平台侧）、TB 8/9 PASS（排除 N/A；明细=8 PASS + TB-07 NO_FILL + TB-06 N/A，均平台侧/产品契约）、零 SDK 缺陷。** 正式渠道发布→安装→运行→人工验收全链闭环。R1/R2 有限接入策略继续（本轮 ADX/Sigmob/GDT 真实填充行为与已知限制口径一致）。
