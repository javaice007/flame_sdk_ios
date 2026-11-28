# 51 · IOS-NATIVE-S3 信息流重进卡加载终局修复报告：Store 去单例化

| 项 | 值 |
|---|---|
| SDK | feature/ios-taku-native-self-render @ **7f7bc92**（本轮零改动） |
| Demo | feature/ios-taku-native-self-render-demo @ **98d6bd1**（已推 origin；上一站 536aab9 delayed-retry） |
| 基线 | bf29abc 未动；未发布、未进 S4 |
| 结论 | **PASS**——重进场景两轮会话 8 加载 / 8 曝光全通，负责人确认"这会都对了" |

## 1. 问题定义

S3-FINAL 批次 B 验收通过后，负责人真机操作暴露残留缺陷：**信息流页退出（fullScreenCover dismiss）→ 重进，部分槽位卡在"加载中"**。特征：

- SDK 侧加载链路完整：全部槽位 Idle→Loading→Ready→MaterialReady（素材侧无问题）
- 卡住的是绑定环节：仅部分槽位触发 Rendering→Rendered→Show，其余永不触发
- 间歇性：首轮进入必正常，重进才复现；`devicectl` 冷启动自动导航时又常正常（交互路径差异）

## 2. 排障路径（4 层递进）

| # | 假设 | 动作 | 结果 |
|---|---|---|---|
| H1 | LazyVStack 懒创建导致离屏槽位无 bind 触发 | LazyVStack→VStack（@536aab9 前身） | 首进改善，重进仍复现 |
| H2 | 单例槽位 bindRequested 残留（45 号报告已修过一型） | load()/destroyAll() 重置标志 | 部分改善，重进仍复现 |
| H3 | 布局时序：首帧 root 0×0 挡住 bind 门禁 | tryBindOnce 0.3s 延迟重试（@536aab9） | 部分改善，重进仍复现 |
| H4 | **Store 单例本身跨会话状态残留** | **去单例化**（@98d6bd1） | **终局修复** |

H1~H3 均为真实缺陷（已各自提交），但都是表层；H4 才是重进场景的根因宿主——单例 Store 里的死 Coordinator、过期触发器、陈旧 bindRequested 只要存在一次泄漏，重进后必然随机命中。

## 3. 终局修复：去单例化（Demo @98d6bd1）

`SelfRenderFeedStore` 从 `static let shared` 改为 **页面级实例**：

- `@StateObject private var store = SelfRenderFeedStore()`——每次进页面全新创建，跨会话残留**机制上不可能**（旧 Store 随页面销毁而释放）
- 依赖注入替换全部 `shared` 引用：状态概览卡 `FeedStatusOverviewCard(store:)`、操作栏 `FeedActionBar(store:)`、诊断 `SelfRenderFeedDiagnostics.dumpAll(for:)`
- `FeedEventLogStore.shared` 保持全局（诊断日志存储，跨会话无害）
- 变更面：单文件 11 处，SDK 侧零改动

## 4. 真机验收（console-58）

部署后负责人实机操作：进入（4/4 曝光）→ 返回 → 重进（4/4 曝光），日志对账：

| 指标 | 值 | 判定 |
|---|---|---|
| Idle→Loading | 8（2 会话 × 4 槽） | ✅ |
| onAdShow | 8 | ✅ 每次加载全部渲染曝光 |
| MaterialReady | 16（含状态行重复计数） | ✅ |
| 负责人确认 | "这会都对了" | ✅ |

## 5. 附带事件：真机签名链中断与恢复

修复后重建真机包时签名失败三轮，挖 23:30 成功产物反推出真机签名配方（**必须显式记录，防复发**）：

- **构建期临时补丁 pbxproj**（构建部署后保持不提交，随会话沿用）：
  - `PRODUCT_BUNDLE_IDENTIFIER`: com.adsurge.demo → **com.flame.yls**
  - `DEVELOPMENT_TEAM`: "994418612@qq.com"（无效字符串）→ **ULCWVQVQY2**
  - `CODE_SIGN_STYLE`: **Automatic**（盘上已有 Xcode 托管 profile，免账号免联网）
- ❌ Manual 模式不可用：Xcode 托管 profile 会被拒（"Xcode managed, but signing settings require a manually managed profile"），拷贝到 `~/Library/MobileDevice/Provisioning Profiles/` 同样被拒（按 UUID 识别）
- 签名身份：`Apple Development: Shiru Zhou (7DZ6CT76WK)`，密钥链可用；com.adsurge.demo 无任何 profile
- DerivedData 固定用 `adshurge-ios-demo-ajdvgiitfgimkifkejcqecojfbfu`（含缓存，增量构建快）

## 6. 状态与披露

- Demo 分支推进：536aab9（delayed-retry）→ **98d6bd1**（去单例化），均已推 origin
- 未提交保留：`adshurge-ios-demo.xcodeproj/project.pbxproj` 签名补丁（真机构建前提，按惯例不提交）
- 未跟踪杂物：`p1logs/`（临时日志，后续随收口清理）
- SDK 侧零改动；50 号报告结论（FINAL-01~10）不受影响——本轮是 Demo 宿主层缺陷，非 SDK 缺陷
- 排障期间 H1/H2/H3 三个中间修复保留：各自独立成立（懒创建布局时序、请求标志卫生），与 H4 叠加构成完整防御纵深

## 7. 交付物清单

- [50 号报告](50_IOS-NATIVE-S3-FINAL-REPORT.md)（S3-FINAL）
- console-58.log（验收日志，evidence/ios-native-s2/device/）
- Demo commit：98d6bd1（去单例化）/ 536aab9（delayed-retry）
- 接入文档：FLAME-NATIVE-SELF-RENDER-INTEGRATION-GUIDE.md（不受本轮影响）
