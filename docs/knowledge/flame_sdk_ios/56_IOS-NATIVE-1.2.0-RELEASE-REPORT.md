# 56 · IOS-NATIVE-1.2.0-RELEASE 报告：Flame iOS SDK 1.2.0 正式双线发布及最终收口

| 项 | 值 |
|---|---|
| 正式版本 | **1.2.0（RELEASED · 2026-11-29）**，GENERAL_OFFICIAL 正式通用版本 |
| 正式 Tag | **1.2.0**（annotated，tag 对象 8d0cfb0…，绑定发布资产提交 **5b1ccfd**；docs 收尾不移动 tag，1.1.1 先例） |
| 正式分支 | release/ios-dual-line：**9acade0**（本地=origin=github distribution 三端一致） |
| 发布状态 | **TK/TB 双线正式发布成功 + 正式渠道安装验证通过** |
| R1/R2 | OPEN（方案 B 有限合规接入；不描述为已解决） |

## 1. 负责人授权与发布基线（PUB-01）

负责人明确批准 1.2.0 正式发布（本指令即授权）。fetch 复核：release=origin=distribution=5b1ccfd 起步、feature=db3fb5e、Demo=98d6bd1=origin；无并行推进。冻结口径（30MB 不适用/TB 例外不适用/13 源全保留/方案 B）全程遵守。

## 2. 发布前文档补正（PUB-02）

- 手册 7 项：白屏指引改为"保留诊断信息+技术支持渠道；未经平台确认不得隐藏/替换 MediaView、不得修改真实曝光"；multiImageViews 语义按实际实现修正（数组不能存 nil → 按序对齐逐位填充、缺图占位、数量无需相等）；错峰=可选建议不承诺填充；示例证据更新为 1.2.0 真实 CocoaPods 客户工程编译链接；素材字段 nullable/标量默认值与公共头一致性核对；客户手册自足化（移除内部矩阵/厂商单依赖）
- 厂商单：白屏归因/容器尺寸≠官方最小尺寸证实/CALLBACK_NOT_RECEIVED 口径/UIKit API≠厂商认可/VENDOR-07 补真机日志证据（console-9/10 "revenue dropped" 6 次命中）——总数 7 项
- **diff 证明**：fc3309f→22f14fe 仅 docs 两文件+55 号报告（零产品源码/测试/构建配置变更）✓，未重跑 XCTest（符合 §2 授权）

## 3. 正式产物校验（PUB-03/04/05）

使用 S6-FINAL 已验收候选（**零重建**）：复核 B 包字节 TK=d8a8939f…/TB=a4f41739…与批准值逐字节一致 ✓；staging 到 release 分支根路径（分发布局）后 staged SHA 逐字节复核一致 ✓；14 公共头/modulemap/版本元数据（Info.plist=1.2.0）/双线符号隔离/依赖锁版（AnyThinkiOS 6.5.84 / ToBid-iOS 5.10.3 / 全 Adapter）承 S6-FINAL §5 全部检查结论 ✓；vendored_frameworks 路径（TK=根目录 / TB=tb/ 子目录）与 tag 内容一致 ✓

## 4. 分发链路（PUB-05/07）

按 39 号（1.1.1 正式通用版）同链路执行，未引入新架构：源码仓 gitee origin + 分发仓 github distribution（branch+tag 推送）+ spec 仓 github javaice007/flame-specs（main）；**正式 Tag 1.2.0 @5b1ccfd 已推双远端（ls-remote 口径见 §9）**；flame-specs @**e9fdac4** "release(ios): publish 1.2.0 specs"（仅新增 flame_sdk_ios/1.2.0 与 flame_sdk_ios_tb/1.2.0 两份 spec；1.1.x 及全部历史版本零改动）；spec 三重门禁全过（非空 7596/7664B、ruby -c ×2、pod ipc ×2、**staged SHA==源仓 podspec 成对一致** TK 67f680b7…/TB 2ff6a1c1…）；source.tag=1.2.0→github 分发仓 ✓（Podspec 版本与二进制身份完整一致，不存在"改版本号发旧二进制"）

## 5. 正式发布命令及结果（PUB-08/09）

```
git push origin release/ios-dual-line          # fc3309f..5b1ccfd（gitee）
git push origin 1.2.0                          # [new tag]
git push distribution release/ios-dual-line    # bf29abc..5b1ccfd（github，Clash 7897 代理）
git push distribution 1.2.0                    # [new tag]
# flame-specs（独立仓）
git commit "release(ios): publish 1.2.0 specs" && git push origin main   # 4db31a8..e9fdac4
```

**TK_PUBLICATION=SUCCESS**｜**TB_PUBLICATION=SUCCESS**（同链路双 spec 同批推送；无单线失败，无需 §6 补偿方案）

## 6. 正式渠道安装验证（PUB-10/11/12）

正式渠道真实解析（flame-specs source + --repo-update，最小客户宿主构建）：

| 线 | 解析结果 | 拉取字节 SHA256 | 构建 | 链接产物证据 |
|---|---|---|---|---|
| **TK** | flame_sdk_ios 1.2.0 + 全依赖闭包 | **arm64=d8a8939fda055d42… ✓ / sim=03da01eb10f70d1c…** | **BUILD SUCCEEDED** | ObjC 示例类符号 ✓ + Swift 示例 118 符号 ✓ + 二进制含 1.2.0 串 ✓ |
| **TB** | flame_sdk_ios_tb 1.2.0 + 全依赖闭包 | **arm64=a4f41739907be7a0… ✓ / sim=05d787419725f986…** | **BUILD SUCCEEDED** | FlameTBProvider ✓ / TBFormalProbe ✓ / **零 Taku AT* 定义类**（唯一命中=Apple ATT 未定义引用）✓ / 二进制含 1.2.0 串 ✓ |

客户实际安装获得的 SDK 二进制 SHA 与正式批准产物**逐字节一致**（解压后文件级比较，非压缩包指纹）✓。14003 契约运行时行为由 TB 回归（15/15 testFactoryOnTBReturnsNilWithExactlyOne14003）承证。

**过程偏差（如实记录）**：宿主首建时 Pods 拷贝脚本未随 -project 构建执行（正确入口=-workspace，Pods 独立工程）；OctopusSDK 三方产物含 llvm_profile 符号，宿主侧以 -fprofile-instr-generate 链接解决——均为**验证宿主构建配置问题，非 SDK 缺陷**。

## 7. 历史保护（PUB-13）

tag 1.1.1=1584422 / 1.1.1.small.1=e92020d 零改动；flame-specs 1.1.0/1.1.1/1.1.1.small.1 及历史版本零改动（diff=e9fdac4 仅 2 新增文件）；主仓根目录 1.1.1 历史产物在旧 tag 完整保留（新 staging 仅前进 release 分支头，历史 tag 内容不受影响）；S5/S6 候选 SHA（4db8bdca…/e4a794bf…）未被发布使用。

## 8. 正式客户交付资料（PUB-14）

evidence/ios-native-s6-final/customer-delivery-package/（已刷新为 RELEASED 版）：TK/TB XCFramework（批准字节）+ 接入手册（RELEASED）+ ObjC/Swift 示例 + Release Notes（RELEASED，2026-11-29）+ DEPENDENCIES.txt；手册 §13 即客户公开兼容性说明（自足）。不含：测试源码/Internal 头/厂商单/内部日志/测试位凭证/签名材料/构建缓存 ✓

## 9. 远端状态核验

- release/ios-dual-line：**gitee origin=github distribution=9acade0**（docs 收尾 cherry-pick 至双远端；tag 1.2.0 仍锚 5b1ccfd）
- feature/ios-taku-native-self-render：origin=3863ad7（专项记录线，含 RELEASED docs 提交）
- flame-specs main = **e9fdac4**
- Demo：98d6bd1=origin（签名补丁保持未提交）
- 未删除任何分支/tag；未改线上广告配置

## 10. R1/R2 有限接入（PUB-15）

**R1_R2_RESOLVED=NO**｜**ADOPTION_POLICY=LIMITED_COMPLIANT_ADOPTION**（负责人方案 B）：首期面向有明确自渲染需求+测试反馈条件客户，优先 ADX/KS 已验证场景；暂停条件（白屏+计费曝光异常/关闭误点击/平台统计异常/崩溃泄漏/厂商指违规/其他重大）继续有效；不自动为全部客户启用；R3–R8 保留不标消除。

## 11. PUB-01–16 验收表

| 门禁 | 结果 |
|---|---|
| PUB-01 授权及基线 | PASS（§1） |
| PUB-02 文档补正 | PASS（§2，diff 证明纯文档） |
| PUB-03 产物 SHA 校验 | PASS（§3，零重建逐字节一致） |
| PUB-04 依赖组合保持 | PASS（§3） |
| PUB-05 Podspec-二进制一致 | PASS（§3/§4，tag 内字节=批准候选） |
| PUB-06 分发包无污染 | PASS（§8） |
| PUB-07 Tag 绑定批准提交 | PASS（1.2.0@5b1ccfd 双远端） |
| PUB-08/09 双线发布 | **SUCCESS ×2**（§5） |
| PUB-10/11 正式渠道安装 | **PASS ×2**（§6，真实 flame-specs 解析） |
| PUB-12 安装 SHA 一致 | PASS（§6，四切片逐字节） |
| PUB-13 历史保护 | PASS（§7） |
| PUB-14 交付资料 | PASS（§8，RELEASED 版） |
| PUB-15 有限接入记录 | PASS（§10） |
| PUB-16 报告与远端核验 | PASS（本报告+§9） |

## 12. 回执

```text
PRODUCT_VERSION=1.2.0
RELEASE_TYPE=GENERAL_OFFICIAL
RELEASE_BRANCH_SHA=9acade0（release/ios-dual-line，docs 收尾；发布资产提交=5b1ccfd）
RELEASE_TAG=1.2.0
RELEASE_TAG_SHA=8d0cfb0（tag 对象；目标提交 5b1ccfd）

TK_POD_NAME=flame_sdk_ios（1.2.0）
TB_POD_NAME=flame_sdk_ios_tb（1.2.0）
TK_PUBLICATION=SUCCESS
TB_PUBLICATION=SUCCESS

TK_DISTRIBUTED_SHA256=d8a8939fda055d429b371259b98e260febd59d38babc03200ab7765204551717（arm64）/ 03da01eb10f70d1c…（sim，完整值见 SHA 清单）
TB_DISTRIBUTED_SHA256=a4f41739907be7a0cf63fa3dd1b0fbe931bdb7760a804133736148b12ec450b0（arm64）/ 05d787419725f986…（sim）
TK_CUSTOMER_INSTALL=PASS（flame-specs 真实解析+构建+链接符号+1.2.0 版本串）
TB_CUSTOMER_INSTALL=PASS（同口径+零 Taku AT* 类隔离验证）

ARTIFACTS_MATCH_APPROVED_CANDIDATE=YES
CUSTOMER_DOCUMENTATION_RELEASED=YES（手册/Release Notes=RELEASED 2026-11-29）
HISTORICAL_RELEASES_PRESERVED=YES

R1_R2_RESOLVED=NO
ADOPTION_POLICY=LIMITED_COMPLIANT_ADOPTION
ONLINE_AD_CONFIG_CHANGED=NO

FINAL_RELEASE_STATUS=RELEASED
```

## 13. 尚未解决的外部兼容性事项（延续披露）

VENDOR-01..07（厂商回复跟踪）；R1 媒体白屏（根因待确认）；R2 关闭仲裁统计影响；R3 KS 视频事件；R4 特殊组件；R5 11 源 NOT_RUN_DEFERRED；R6 组图覆盖；R7 手势累积；R8 迟到收益。均不因发布标记为已解决。

---

*至此正式结束 Flame iOS SDK 1.2.0 原生自渲染专项。不自行启动下一版本开发；不清理历史证据/工作目录/负责人自持文件；专项分支保留待负责人处置。*
