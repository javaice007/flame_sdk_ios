# 63 · IOS-SIM-S3-REPORT：1.2.2 正式双线发布及线上版本验收

| 项 | 值 |
|---|---|
| 发布结论 | **1.2.2 RELEASED**（正式授权发布；发布后线上消费验收+双线真机人工验收全部完成） |
| 分支锚点 | release/ios-dual-line @ ea525c8（=5c124fa Tag 锚 + podspec 门禁修正提交） |
| 正式 Tag | **1.2.2**（annotated @ 5c124fa "chore(ios): stage 1.2.2 approved release binaries"） |
| 双远端 | origin（gitee）+ distribution（github）均已推分支与 Tag（c329bbb→ea525c8） |
| flame-specs | **162ca88**（1.2.2 双 spec；含 podspec 门禁修正提交） |
| 客户文档仓 | a5c6bf7+05549e1（gitee flamesdk-usage-documentation main） |

## 1. 发布内容（1.2.2 = 1.2.1 + 模拟器兼容）

- Apple Silicon 原生 ARM64 模拟器支持：xcframework 双切片形态（ios-arm64 + ios-arm64_x86_64-simulator fat dylib）
- TK 模拟器切片 872KB（AnyThinkSDK=Taku 官方动态库运行时加载）；TB 模拟器切片 41MB（-all_load 全量吸收 Wind 三件套含 category）
- v12→v13 Podfile 兼容片段（post_integrate；链接行条件化+门禁清除+copy 脚本修复+嵌入注入，独立 Pod 参数原位保留）
- 真机接入方式/依赖矩阵/API 合同/收益收敛/最低 iOS 13.0：**全部与 1.2.1 一致，零回归**

## 2. 正式产物 SHA256

| 线 | ios-arm64（真机） | ios-arm64_x86_64-simulator |
|---|---|---|
| TK | b770e9ecc94b9743ffa438d6f1b6ab9604e2ca778053ff8f99b8a5e38e738f09 | 1a955fc245e5f2b7d78c01e873a0e672e4b25e5d7ec160a33d18b47cfaf598a4 |
| TB | 655a1751e241402f30acd298a2b8aec61c5def9449c4aca067cbdf1f7c55216f | cf958c41a8867c49ac62aae8e77ad94d92aeb4cf124fb82ff437f8b846272eae |

## 3. 版本一致性
FLAME_SDK_VERSION（FlameConfigManager.m）=双 podspec=specs 1.2.2=Tag 1.2.2=框架 Info.plist=Demo 运行时显示（getVersion）全部 1.2.2。

## 4. 发布前门禁（15/15 PASS）与发布缺陷修正披露

门禁：真机 Release 构建×2 / 模拟器编译链接×2 / 安装启动×2 / 有效 AppID 初始化×2（TK 0.198s）/ 版本串 / 广告接口安全调用（TK 30 事件）/ 双向隔离（4×零）/ 第三方版本不变 / 13 头文件一致 / 收益接口未恢复 / minos 13.0 / 片段兼容（S2 Alamofire 实证背书）。

**发布过程中发现并修复的交付缺陷（如实披露）**：官方 1.2.2 podspec 初版漏带模拟器门禁清除条件行（S2 时仅在候选副本、升版未随根 spec 携带），TB 官方消费首验暴露。修复：片段升 **v13**（门禁清除并入，自足）；flame-specs 修正 **162ca88**；开发仓 **ea525c8**（已推双远端）。**Tag 1.2.2 二进制产物零变化、Tag 未动**。修后 TB 官方消费清态重验全过。TK 真机包在修正前构建——门禁行仅影响模拟器链接，真机二进制零差异，真机验收有效。

## 5. 正式线上消费验收（T06/T07）

- Demo 移除 :path，specs 正式消费（`pod 'flame_sdk_ios(_tb)', '1.2.2'`）；specs 下载二进制与发布产物逐字节一致（TK sim=1a955fc2…、TB sim=cf958c41…）。
- 模拟器实测（Apple Silicon 原生）：TK init 0.198s+开屏链+前后台+冷启零异常；TB init 成功+生命周期零异常（片段 v13 修后）；均无 dyld/14003/崩溃。UI 自动化后端不可用（idb 未装成），逐入口点按未执行项如实记录，模拟器广告加载不作为验收项。

## 6. 真机安装与负责人人工验收（T08）

| 线 | 安装启动 | 负责人真机人工验收 |
|---|---|---|
| TK 1.2.2 正式版 | ✓（specs 消费构建，四重线别一致） | **PASS** |
| TB 1.2.2 正式版 | ✓（清态重建，四重线别一致，产物含 1.2.2 串+FlameTBProvider） | **PASS** |

## 7. TK 自渲染曝光历史问题披露（不阻塞发布）

现象：自渲染渲染提交（onAdRenderSuccess）后 onAdShow 不回调。定性证据链：候选真机字节=1.2.1 发布字节（逐字节一致）；**官方 1.2.1 同设备复现**；TB（WindMill 自渲染链路）同设备曝光正常；落盘日志 tk_device_selfrender.log 在案。**定性=Taku 平台侧曝光追踪在当前环境的行为，1.2.1 生产既有、非 1.2.2 回归**。建议单独向 Taku 平台上报；不纳入本次修复范围。

## 8. 未解决事项
1. Taku 自渲染曝光追踪问题平台上报（证据包已备：报告 62 §15+63 §7+落盘日志）。
2. 版本接口 api.adsurge.cn/api/v1/sdk/versions 的 ios 值仍为旧版（生产服务端，按纪律未修改，需负责人更新至 1.2.2 以同步文档站版本显示）。
3. CocoaPods 兼容边界=1.16.2 实测（其他版本未测）。
4. Demo 内临时诊断钩子（SelfRenderNativeManager 落盘 selfrender.log）保留在 Demo 工作区，随负责人决定移除。
5. 文档站服务器部署（deploy.sh 拉取新文档）由负责人按既有流程执行。

## 9. 客户升级指引（1.2.2）
真机接入：仅改版本号 1.2.1→1.2.2，零代码改动。模拟器联调：额外追加 Podfile-snippet.rb（v13，随 sim-candidate 交付，全文见接入文档"模拟器联调"章节）。

## 10. 专项收口与冻结（IOS-SIM-FINAL，各仓终态）

| 仓库 | 分支 | 本地 HEAD | 远端 | 推送结果 |
|---|---|---|---|---|
| Flame iOS SDK 开发仓 | release/ios-dual-line | eadec9c | origin/distribution = eadec9c | ✓ 双远端一致 |
| GitHub 二进制分发仓 | Tag 1.2.2 @ 5c124fa | （同提交推送） | Tag 双远端一致 | ✓（二进制不可变） |
| flame-specs | main | 162ca88 | origin/main = 162ca88 | ✓ |
| adsurge-ios-demo | feature/ios-taku-native-self-render-demo | 22c4820 | origin（gitee kanghaijun）= 22c4820 | ✓ |
| 客户接入文档仓 | main | b5a5c92 | origin（gitee）= b5a5c92 | ✓ |

- v13 片段为唯一当前推荐版本（片段全文已入客户文档 quickstart；v12 不再出现于文档，仅存于开发仓 git 历史）。
- Demo 工作区保留负责人 pbxproj 签名补丁（未提交，原样保护）；Demo 已还原临时诊断钩子并重装真机一致性版本。
- **IOS-SIM-S0～S3 专项全部完成，正式冻结。**

