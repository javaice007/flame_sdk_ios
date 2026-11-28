# Taku 原生自渲染逐源兼容性矩阵（Flame iOS SDK · TK 线）

> 基准版本：AnyThinkiOS 6.5.84 + 官方自渲染 adapter 路径（S2/S3 冻结候选，SDK @4917ff0 纯文档基线，产品码=7f7bc92）
> 盘点日期：2026-11-29（S4，负责人 2026-11-28 决策：取消逐源真机强制门禁，改为兼容性备案）
> 判定口径：状态只标注**本专项（宿主自渲染）**的验证深度；「官方支持」指 Taku 官方 adapter 声称能力，
> 不代表 Flame 已验证。历史 1.1.0 口径（TK 13 源）为依据，源名以 Taku 后台/podspec 为准。

## 状态图例

| 标记 | 含义 |
|---|---|
| VERIFIED_DEVICE | 真机多轮验收通过（S2/S3，含关闭/收益/生命周期） |
| VERIFIED_DEVICE_PARTIAL | 真机多轮通过，但存在未收口 PARTIAL 子项（详见备注） |
| NOT_RUN | 本专项未真机验证；仅表明 Adapter 依赖存在，**不表明该版本明确支持原生自渲染**（官方能力未核验） |
| NOT_RUN_DEFERRED | NOT_RUN 且负责人已决策：按实际投放/客户反馈开展针对性验证 |
| OUT_OF_SCOPE | 本专项范围外（历史证据属其他形态，不可引用为自渲染证据） |

## TK 线 13 源 × 自渲染验证状态

| # | 广告源 | Adapter / 底层 SDK（podspec 实测） | 自渲染验证状态 | 备注 |
|---|---|---|---|---|
| 1 | **Taku ADX**（AdxSmartdigimktCN，即酷盈 SDM） | AnyThinkMediationAdxSmartdigimktCNAdapter 6.5.90.2.1 / SmartdigimktCNSDK 6.5.90 | **VERIFIED_DEVICE** | S2-R2 批次 A（淘宝/京东/美团创意）、S3-FINAL 批次 A 复验 + 批次 B 信息流 4 槽；统一关闭（FLAME_USER_CLOSE 恰一次）、收益 exact CNY、后台 2026-11-28 实投 180 展示/ADX 当日填充率 99.67% |
| 2 | **快手 KS** | AnyThinkMediationKuaiShouAdapter 5.9.10.1.2.0 / KSAdSDK | **VERIFIED_DEVICE_PARTIAL** | 真机多轮（视频创意、关闭、收益）；PARTIAL 子项：KS 奖励弹窗 PARTIAL（49/50 号报告）、视频开始/结束事件 CALLBACK_NOT_RECEIVED（VENDOR-04，转厂商单）；后台实投 161 展示 |
| 3 | 腾讯优量汇 GDT | AnyThinkMediationGDTAdapter 4.16.10.2.0 | **NOT_RUN_DEFERRED** | 未真机验证；官方自渲染支持能力未核验，不预设 |
| 4 | 百度 | AnyThinkMediationBaiduAdapter 10.070.2.0 | **NOT_RUN_DEFERRED** | 未真机验证；历史百度开屏崩溃证据属开屏形态 OUT_OF_SCOPE，不作为自渲染结论 |
| 5 | 穿山甲 CSJ | AnyThinkMediationTTAdapter_Mix 7.8.0.5.2.1 | **NOT_RUN_DEFERRED** | 未真机验证 |
| 6 | GroMore | AnyThinkMediationGromoreAdapter 7.8.0.5.2.1 | **NOT_RUN_DEFERRED** | 未真机验证 |
| 7 | 美数 MS | AnyThinkMediationMSAdapter 3.0.15.0.2.0 | **NOT_RUN_DEFERRED** | 未真机验证 |
| 8 | ZY（章鱼，OctopusSDK） | AnyThinkMediationZYAdapter 2.6.10.7.2.0 / OctopusSDK 2.6.10.7 | **NOT_RUN_DEFERRED** | 未真机验证；底层 SDK 与 TB 线章鱼同源不同线 |
| 9 | Funlink | AnyThinkMediationFunlinkAdapter 2.9.0.3.3.2.0 | **NOT_RUN_DEFERRED** | 未真机验证 |
| 10 | 倍孜 BeiZi | AnyThinkMediationBeiZiAdapter 5.5.6.0.2.0 | **NOT_RUN_DEFERRED** | 未真机验证；与 TB 线"倍孜 AdScope"为不同产品线，勿混淆 |
| 11 | Sigmob | AnyThinkMediationSigmobAdapter 5.1.3.2.0 | **NOT_RUN_DEFERRED** | 未真机验证；历史 Sigmob 激励证据属激励形态 OUT_OF_SCOPE |
| 11a | AdGain（单独集成） | AdGainSDK + AdGainSDKTakuAdapter 4.2.7.1 | **NOT_RUN_DEFERRED** | 非 Taku 下载中心范围，单独集成；自渲染未验证 |
| 11b | FSUnion（单独集成） | FSUnionAdSDK 1.0.8.0 | **NOT_RUN_DEFERRED** | 非 Taku 下载中心范围，单独集成；自渲染未验证 |

> 矩阵行号说明：AdGain/FSUnion 标 11a/11b 以保持「TK 13 源」口径（此二者独立于 Taku 下载中心清单，**独立集成路径，不能认定与官方 Taku Adapter 同构**）。
> 「已验证」仅指 Flame 真机验收事实；「官方支持」指 Taku 文档声称能力，两者分开口径，互不推断。

## 已验证证据索引（Taku ADX + 快手）

| 证据 | 位置 |
|---|---|
| S2-R2 批次 A 单条页 A01–A07 全 PASS | 44 号报告（关闭/收益/点击/返回/重载） |
| S3-FINAL 批次 A 复验 A01–A05 | 50 号报告 |
| S3-FINAL 批次 B 信息流 B1–B5 全 PASS | 50 号报告（4 槽曝光/关闭隔离/会话生命周期） |
| 统一关闭 100% 成功 / 0 误点击 | 44 号报告 + VENDOR-01 现状栏 |
| 重进卡加载终局修复 + 8/8 曝光 | 51 号报告 + console-58 |
| 真机 console 日志 / 截图 | evidence/ios-native-s2/device/（94 件，console-1..58 + 截图） |
| 后台实投数据 2026-11-28 | ADX 180 展示（ADX 当日填充率 99.67%）+ KS 161 展示 = 341 展示，**整体填充率 99.12%**（负责人提供） |
