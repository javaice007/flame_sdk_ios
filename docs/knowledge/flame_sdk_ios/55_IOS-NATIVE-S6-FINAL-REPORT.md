# 55 · IOS-NATIVE-S6-FINAL 报告：Flame iOS SDK 1.2.0 正式通用版本构建、验收及双线分支合并

| 项 | 值 |
|---|---|
| 正式版本 | **1.2.0**（GENERAL_OFFICIAL 正式通用版本，非客户定制轻量版） |
| 包体门禁 | **30MB 门禁不适用**（负责人决策：客户定制要求；TB 超限例外随之不适用；S5 数据仅技术参考） |
| R1/R2 处置 | **方案 B：限定范围、符合平台规则的有限客户接入**（未来发布后启用策略；非本轮发布授权） |
| 版本提交 | **8bf7554** chore(release): prepare Flame iOS SDK 1.2.0 |
| 归档提交 | **fc3309f** archive(ios): 1.2.0 final candidate A/B packages |
| 正式分支 | release/ios-dual-line：**bf29abc → fc3309f（ff-only 已合并、已推 origin）** |
| 最终状态 | **FINAL_STATUS=READY_FOR_RELEASE**；**PUBLICATION_AUTHORIZATION=WAITING_FOR_OWNER** |

## 1. 负责人决策与版本边界（§0/§4.1）

1.2.0 为正式通用版本；历史 30MB IPA 门禁属特定客户定制要求，本轮起不适用（TB 历史超限例外随之取消）；S5 六样本测量数据保留为技术参考（来自特定宿主与依赖组合，不构成发布门禁或客户包体承诺）。保留全部 13 源/Adapter/广告功能/双线互斥架构/iOS 13/零新增依赖。

## 2. Git 开工基线（§2）

fetch 复核：SDK HEAD=origin=31d28dc；Demo 98d6bd1=origin（签名补丁未提交 ✓、页面级 Store 保持 ✓、候选 SDK 引用=本地 pod ✓）；release 双端=bf29abc（零并行推进）；merge-base=bf29abc（全程 ff 可达）；tag 1.1.1=1584422 / 1.1.1.small.1=e92020d 完好。

## 3. 安全审计（§3，RELEASE-02）

bf29abc→31d28dc 全量 966 变更文件扫描：9 处密钥模式命中全部为良性（图片失效 token/测量脚本变量/OC ivar）；真实凭证 0。分类：

- **A（内部 SDK 源仓允许）**：测试位凭证（SDK_test b64032443515 等，仅存在于 flame_sdk_iosTests 与内部文档）；证据中本地绝对路径（/Users/khj/…）
- **B（客户交付允许）**：podspec vendored xcframework + 公开文档/示例（零测试源码/零 Internal 头/零凭证）
- **C（禁止共享）**：未发现违规入库；证书/私钥/profile 0

## 4. 1.2.0 版本修改清单（§4，RELEASE-03）

| 位置 | 更新 |
|---|---|
| flame_sdk_ios/core/FlameConfigManager.m:17 | FLAME_SDK_VERSION = @"1.2.0" |
| flame_sdk_ios.podspec:27 | s.version = 1.2.0 |
| flame_sdk_ios_tb.podspec:33 | s.version = 1.2.0 |
| project.pbxproj ×4 | MARKETING_VERSION = 1.2.0 |
| 接入手册 | 适用版本 1.2.0，状态 READY_FOR_RELEASE |
| Release Notes | READY_FOR_RELEASE + 包体口径修正（30MB 非门禁） |

（SDK 工程无 project.yml——版本权威机制为 pbxproj 直管，54 号演练已验证 4 锚点完备；历史报告/发布记录原文未改写。）

## 5. 1.2.0 双线正式候选构建（§5，RELEASE-04/05）

隔离 worktree @8bf7554 构建：**TK BUILD 完成 ✓ / TB BUILD 完成 ✓**；16 项产物检查全 PASS：

| 检查 | 结果 |
|---|---|
| 14 公共头逐字节一致 / Internal-Testing 暴露 0 | ✓ / ✓ |
| TK 定义 WindMill/Tb* 类=0；TB 定义 AT* 类=0（互斥） | ✓ / ✓ |
| 测试/Fake 符号 0；gcov 0；S2Diag 调试串 0 | ✓ |
| Info.plist CFBundleShortVersionString=**1.2.0**；运行时版本串 1.2.0 在二进制 | ✓ |
| modulemap ✓；签名/凭证文件 0；依赖锁版（AnyThinkiOS 6.5.84 / ToBid-iOS 5.10.3）✓ | ✓ |

**1.2.0 最终 SHA256（完整值）**：
- **TK 主二进制 = d8a8939fda055d429b371259b98e260febd59d38babc03200ab7765204551717**
- **TB 主二进制 = a4f41739907be7a0cf63fa3dd1b0fbe931bdb7760a804133736148b12ec450b0**
- 逐文件+目录聚合指纹：evidence/ios-native-s6-final/customer-sha256-manifest-1.2.0.txt（82 行）
- 旧 S5/S6 候选 SHA（4db8bdca…/e4a794bf…）不作为 1.2.0 产物身份
- 体积记录（非门禁）：TK xcframework 2.8MB / TB 2.4MB（目录字节）；S5 IPA 测量保留为技术参考

## 6. 1.2.0 最终自动化回归（§6，RELEASE-09/10/11）

版本元数据变更口径（一轮最终完整回归）@8bf7554：

| 线 | 用例 | 失败 | 退出码 | xcresult |
|---|---|---|---|---|
| TK | **92/92** | 0 | 0（TEST SUCCEEDED） | build/test-tk-rfinal.xcresult（已归档） |
| TB | **15/15** | 0 | 0（TEST SUCCEEDED） | build/test-tb-rfinal.xcresult（已归档） |

零非预期退出/重启；TK 92 口径保持（80+4+7+1 并存隔离）；TB 15 适用 + 14 不适用清单沿用 S5 对账。

## 7. 客户集成构建与交付核验（§7，RELEASE-13/14/15）

1.2.0 TK 候选经真实 CocoaPods 解析（vendored podspec + AnyThinkiOS 6.5.84 依赖闭包）接入最小客户工程，两交付示例完整编译链接：**BUILD SUCCEEDED（退出码 0）**；链接产物 nm 证实：ObjC 类符号 ✓ + Swift 示例 118 符号 ✓ + 二进制含 1.2.0 版本串 ✓；flame 为静态链接进主二进制（Frameworks/ 仅动态三方）✓。零 Demo 私有类、零 Internal/Testing 头、零第三方直接调用。

正式客户文档（READY_FOR_RELEASE）：接入手册 13 章节完整（1.2.0 适用版本已标注）；Release Notes READY_FOR_RELEASE（如实口径：仅 ADX/KS 已验证；包体数据=技术参考非门禁）。

## 8. R1/R2 有限接入决策（§8，RELEASE-16）

**R1_R2_DECISION=LIMITED_COMPLIANT_ADOPTION**（负责人方案 B，已记录）；**R1_R2_RESOLVED=NO**（根因/统计影响待厂商 VENDOR-03/02，ADX/KS 真机验证不消除）。首期范围=具备自渲染刚需与反馈条件的客户；ADX/KS 已验证、其余 11 源 NOT_RUN_DEFERRED（未验证≠不支持）；暂停条件（白屏+计费曝光异常/关闭误点击/平台统计异常/崩溃泄漏/厂商指违规/其他重大）已记录于 53 号 §10 与 54 号 §S6-12；R3–R8 保留不标消除；TB 包体例外不适用。

## 9. 待发布产物归档（§9，RELEASE-17）

- **A 内部验收证据包**：evidence/ios-native-s6-final/（最终轮 xcresult×2 + 测试/构建/链接日志 + SHA 清单 82 行 + 依赖清单）
- **B 待发布客户交付包**：evidence/ios-native-s6-final/customer-delivery-package/（TK/TB xcframework + 手册 + 示例×2 + Release Notes + DEPENDENCIES.txt）——仅存内部源仓，未推任何客户可访问分发渠道
- 客户包边界核验：无测试源码/Internal 头/厂商单/测试位凭证/原始日志/签名配置/构建缓存

## 10. 正式双线分支合并证据（§10，RELEASE-19/20/21）

合并前最终确认（fetch 后）：origin/release=bf29abc、merge-base=bf29abc、merge-tree 0 冲突 → **纯 fast-forward**。执行（负责人已批准）：

```
git checkout release/ios-dual-line && git pull --ff-only origin release/ios-dual-line
git merge --ff-only fc3309f
git push origin release/ios-dual-line    # bf29abc..fc3309f，无 --force
```

**合并后复核**：release 本地=origin=**fc3309f** ✓；合并提交=归档提交=最终验收提交一致 ✓；版本锚点抽查=1.2.0 ✓；与候选构建源码（8bf7554）差异=纯文档/证据（fc3309f 提交范围即证明）✓；**未创建 1.2.0 tag（git tag 0 命中）✓**；旧 tag/旧产物未动 ✓；distribution 远端未推送（未触发任何自动发版链路）✓；未合并未推送授权边界外的任何远端。

## 11. 合规回滚方案（RELEASE-22）

客户层回 pin `pod 'flame_sdk_ios', '1.1.1'`（或 1.1.1.small.1 精确 pin）/ TB 同理；源码层 git revert（不抹历史）；分发层版本不可变（不删旧版本/不覆盖历史产物）；止损走 1.2.1 修复版。发布前稳定锚：TK/TB 上一稳定=1.1.1（产物 TK fda79093…/TB bfbd044e…）。

## 12. 待发布客户交付清单（RELEASE-23）

TK XCFramework（d8a8939f…）｜TB XCFramework（a4f41739…）｜接入手册（READY_FOR_RELEASE）｜ObjC/Swift 示例（876e97ab…/b5b99862…）｜Release Notes（READY_FOR_RELEASE）｜DEPENDENCIES.txt —— 全部位于 evidence/ios-native-s6-final/customer-delivery-package/

## 13. RELEASE-01–24 验收表

| 门禁 | 结果 | 依据 |
|---|---|---|
| RELEASE-01 基线明确 | PASS | §2 |
| RELEASE-02 安全审计 | PASS | §3（A/B/C 分类，0 真实凭证） |
| RELEASE-03 版本一致 | PASS | §4（4 锚点+文档全 1.2.0） |
| RELEASE-04/05 双线构建 | PASS | §5 |
| RELEASE-06 头/符号隔离 | PASS | §5（14 头一致+互斥） |
| RELEASE-07 无污染 | PASS | §5（0 测试/诊断/凭证） |
| RELEASE-08 依赖与源保留 | PASS | §5（锁版+13 源全保留） |
| RELEASE-09/10/11 最终回归 | PASS | §6（92/15 全 0 失败 exit 0） |
| RELEASE-12 SHA 清单 | PASS | §5（完整值+逐文件） |
| RELEASE-13 客户集成链接 | PASS | §7（BUILD SUCCEEDED+nm 证据） |
| RELEASE-14/15 文档与 Notes | PASS | §7（READY_FOR_RELEASE） |
| RELEASE-16 R1/R2 决策 | PASS | §8（方案 B 已记录） |
| RELEASE-17 包隔离 | PASS | §9（A/B 分立） |
| RELEASE-18 历史保护 | PASS | §2/§10（tag/产物零改动） |
| RELEASE-19 合并前验收 | PASS | §10（预检全绿） |
| RELEASE-20 安全合并 | PASS | §10（ff-only 已执行） |
| RELEASE-21 远端对齐 | PASS | §10（release 双端=fc3309f） |
| RELEASE-22 回滚方案 | PASS | §11 |
| RELEASE-23 产物身份 | PASS | §12 |
| **RELEASE-24 发布权限保护** | **PASS** | **未创建 tag/未 pod 发布/未推分发产物/未改线上配置；权限在负责人** |

## 14. 最终状态与负责人下一步

**FINAL_STATUS=READY_FOR_RELEASE**；**PUBLICATION_AUTHORIZATION=WAITING_FOR_OWNER**。待负责人明确授权后方可执行：①创建 1.2.0 正式 tag ②CocoaPods 正式发布 ③客户分发仓产物推送 ④客户推广启动。发布后建议按 54 号 §S6-09 合并后流程重验分发产物 SHA。

至此，原生自渲染专项全部开发、验收及合并工作结束。

## 15. 回执

```text
PRODUCT_VERSION=1.2.0
RELEASE_TYPE=GENERAL_OFFICIAL
CUSTOMER_CUSTOM_PACKAGE_MODE=NO
IPA_30MB_GATE=NOT_APPLICABLE
TB_SIZE_EXCEPTION=NOT_APPLICABLE
IPA_REMEASUREMENT=NOT_REQUIRED

SDK_FEATURE_HEAD=fc3309f
SDK_RELEASE_HEAD=fc3309f
SDK_RELEASE_ORIGIN_HEAD=fc3309f
DEMO_HEAD=98d6bd1

TK_BUILD=SUCCESS
TB_BUILD=SUCCESS
TK_FINAL_TEST_COUNT=92
TK_FINAL_TEST_FAILURES=0
TK_FINAL_TEST_EXIT_CODE=0
TB_FINAL_TEST_COUNT=15
TB_FINAL_TEST_FAILURES=0
TB_FINAL_TEST_EXIT_CODE=0

TK_FINAL_SHA256=d8a8939fda055d429b371259b98e260febd59d38babc03200ab7765204551717
TB_FINAL_SHA256=a4f41739907be7a0cf63fa3dd1b0fbe931bdb7760a804133736148b12ec450b0
PUBLIC_HEADERS_IDENTICAL=YES
CROSS_LINE_SYMBOL_ISOLATION=YES
DEPENDENCIES_UNCHANGED=YES
AD_NETWORKS_PRESERVED=YES

OBJC_EXAMPLE_BUILD_LINK=BUILD_SUCCEEDED（1.2.0 候选真实链接，符号已验证）
SWIFT_EXAMPLE_BUILD_LINK=BUILD_SUCCEEDED（同上）
INTEGRATION_GUIDE_READY=YES（READY_FOR_RELEASE，13 章节）
RELEASE_NOTES_READY=YES（READY_FOR_RELEASE）
CUSTOMER_DELIVERY_PACKAGE_READY=YES（evidence/ios-native-s6-final/customer-delivery-package/）

R1_R2_DECISION=LIMITED_COMPLIANT_ADOPTION
R1_R2_RESOLVED=NO

FINAL_TECHNICAL_ACCEPTANCE=PASS
RELEASE_BRANCH_MERGED=YES（bf29abc→fc3309f ff-only）
RELEASE_BRANCH_PUSHED=YES（origin；distribution 未推）

HISTORICAL_TAGS_PRESERVED=YES（1.1.1/1.1.1.small.1 未动）
HISTORICAL_ARTIFACTS_PRESERVED=YES（fda79093…/bfbd044e… 未动）

NEW_RELEASE_TAG_CREATED=NO
COCOAPODS_RELEASE_EXECUTED=NO
PUBLIC_DISTRIBUTION_EXECUTED=NO
ONLINE_AD_CONFIG_CHANGED=NO

FINAL_STATUS=READY_FOR_RELEASE
PUBLICATION_AUTHORIZATION=WAITING_FOR_OWNER
```
