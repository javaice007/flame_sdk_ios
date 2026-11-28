# 43 · IOS-NATIVE-S2-R1 报告：Demo 布局/交互整改 + 通用缺陷修复

| 项 | 值 |
|---|---|
| 阶段 | IOS-NATIVE-S2-R1（S2 阻断项整改轮，负责人暂不批准 S2 后返工） |
| 日期 | 2026-11-28 |
| SDK 仓 | flame_ios_sdk @ feature/ios-taku-native-self-render（基线 2780f22 之上新增 R1 提交） |
| Demo 仓 | adsurge-ios-demo @ feature/ios-taku-native-self-render-demo（0d8f2d0 之上新增 R1 提交） |
| 测试位 | q34584612782（TK 线真机；app=SDK_test b64032443515） |
| 结论 | **PASS_WITH_DISCLOSURE**：布局/交互阻断项全部修复并真机复验通过；SDK 两处通用缺陷最小修复；点击/关闭"实击"仍待一次人工点按（转 S3） |

## 1. 复现与根因（Phase 0）

### 1.1 布局缺陷复现
R1 启动时真机复现了负责人截图中的全部阻断项（整改前截图已归档）：
- 广告卡 h=834pt（1280×720 横版素材）独占整屏，操作区/日志区在视口外；
- 旧页操作按钮与日志面板与广告区无分区概念（旧版为单 ScrollView 混排）;
- 状态文案无生命周期语义（Rendered 曾显示为"已曝光"）;
- 事件日志 String 混排、无轮次标记、无折叠/清空。

### 1.2 三层根因（ViewDiag 视图树实证）
对"渲染后的容器"做视图树 dump + 关键点 hitTest（容器自动诊断机制，env `SELF_RENDER_DIAG=1` 曝光后自动 dump）：

**根因 A（Demo 层）**：旧页广告容器高度由 SwiftUI 固定占位（100/300pt）决定，UIKit 渲染结果高度从未回传 SwiftUI；信息流大卡同理。→ §2 的动态高度容器机制。

**根因 B（SDK 通用缺陷 1）**：Taku `rendererWithConfiguration` 会按**素材原生尺寸**重排宿主根视图——1280×720 素材把宿主根视图宽拉到 1280pt，装在 378pt 宽的 nativeADView 内左对齐越界：
```
container(378×834) > wrapper(378×834) > ATNativeADView(378×834) > root(1280×834) > icon/title/media/close/cta/adMark
```
关闭按钮位于 x≈1248（可视区外）、CTA x≈1180、广告字样 x≈12,y≈801（可视区外）；hitTest 实证四点全 nil（close @{1259,19}→nil、cta @{1224,809}→nil）。整改后（root-pin）：
```
root({0,0},{378,326})，close hitTest @{357,19}→UIButton{{346,8},{22,22}} ✓
mediaSlot @{189,170}→UIView ✓   cta @{312,302}→UILabel ✓   title @{200,19}→UILabel ✓
```
修复=渲染提交后在 Binder 内把宿主根视图钉回其容器边界（宽度/顶部跟随容器、高度由宿主 Auto Layout 链自解）；宿主约束链按容器宽重新求解，全部插槽回到可视区。**该修复只动 TK 线 Binder（At 前缀，TB 线编译隔离）**。

**根因 C（SDK 通用缺陷 2）**：`selfRenderAdapterRevenueDidArrive` 只在 MaterialReady 状态放行收益，
真机 5/5 轮实测**收益一律先于 onAdShow 到达**（Rendered 态到达→全被丢弃，`revenue dropped: no material held (state=Rendered)`）。
修复=窗口放宽到 MaterialReady/Rendering/Rendered（素材持有期一律交付，窗口外照旧丢弃）。
真机复验：5/5 轮 `onAdRevenue` 交付（kuying/Kuaishou Ads，precision=exact CNY，impressionId 各轮唯一）。

## 2. 动态高度传递机制（根因 A 修复）
新增 `SelfRenderAdContainerView`（Demo 仓）：
- `hostRoot` 弱引用宿主根视图；`layoutSubviews` 检测根视图高度变化（>0.5pt）→ `invalidateIntrinsicContentSize` + `onHeightChanged` 主线程回调；
- 单条页：onHeightChanged → manager.cardHeight(@Published) → SwiftUI `.frame(height:)`，占位/卡片**同一容器常驻**（分支切换销毁重建容器会重复 load——布局根因之一）;
- 信息流页：onHeightChanged → slot.intrinsicHeight → 列表行高动态跟随；
- 截图证据：整改前 h=834（素材撑爆占位）、整改后 h=326（同一素材类、容器=内容高度，无溢出）；信息流大卡高度随素材自适应。

## 3. 单条页重构（任务书 §3 布局契约达成）
单屏五区纵向文档流，无重叠、整页可滚动（run3 终态截图实证）：
1. 导航栏；2. SDK 能力+状态卡（未加载/加载中/素材就绪/渲染提交成功/**SDK 正式曝光**/已关闭（可复用）/已释放/加载失败——**渲染成功≠曝光**，渲染提交成功与 SDK 正式曝光是独立状态项）；
3. 独立广告预览区（同一容器常驻，动态高度 h 标注实时显示）；4. 独立操作区（重新加载/主动解绑/视图诊断/销毁实例，位于广告容器之外不参与点击链，按状态启用/禁用）；5. 独立日志区（固定 160pt 内部滚动、最新优先、折叠/清空、条目带类型符号与轮次标记 [Rn]，多轮验证完成/轮次结束曝光✓✗ 直观可读）。

## 4. 点击/关闭链
- clickableViews=[title,desc,cta]（不扩热区）、dislikeButton=close（SDK 接管一键关闭）+ 宿主兜底 unbind；
- hitTest 可达性已实证（§1.2 修复后四点全可命中，close 命中=宿主关闭钮本体）；
- **实击（人工点按→onAdClicked/onAdClosed 恰一次）仍未执行**：本会话用户明确要求"不要让我点"，idb 对物理设备不可用，devicectl 无法合成触点 → 按任务书口径披露为遗留项转 S3（S2 契约与语义已由 75→76 用例模拟器套件锁定）。

## 5. 多轮稳定性（≥5 轮加载/展示/解绑/重载，R11）
run3（修复后构建）5/5 轮全绿 trace（device-console-13.log）：
```
每轮: 开始 → load(~1s) → 素材 → bind returned true → Rendering→Rendered
      → onAdRevenue(kuying/快手, exact CNY, 各轮唯一 impressionId)
      → onAdShow ✓ → 结束（曝光=✓）→ unbind → 下一轮（~6s/轮）
R0–R4 全部 结束（曝光=✓）→ 多轮自动验证完成：共 5 轮
```
整改前 run1 曾出现"R4 提前结束（曝光=✗）"：R1 新增的多轮计时器未绑定轮次身份，过期计时器把下一轮提前结束。
修复=计时器绑定发起轮次（轮次已推进的过期计时器作废）+ 完成判定前置（R4 提前误标不再出现）。run2/run3 双次 5/5 全绿。

## 6. 信息流页同步修复（§7 同步修复达成，此前从未曝光成功过）
信息流页在 S2 从未跑通过曝光链；R1 真机排障顺序：
1. **FeedSlot.ad 是 weak → SDK 实例立即释放、load 永无回调**（判别：单条页 0.9s 回填 vs 信息流 0 回调）→ 改强持有；
2. **首绑触发缺口**：素材就绪时 SwiftUI 参数未变不再调 updateUIView、布局高度也不再变化 → 无触发器；
   → FeedSlot.bindTrigger 直接触发首绑 + tryBindOnce 尺寸门（零尺寸绝不提交给 Binder）+ 零尺寸登记重试；
3. **横版根视图高度未定义**（内部约束不足以自解高度）→ 横版根高定值 100pt；
4. 同 placement 4 路并行 load 全无回填 → 错峰 2s 串行加载。
修复后（run8）：4/4 槽位 bind YES → Rendered → onAdShow（15:01:24.936 起 4 次曝光，截图 device-screen-r1-feed8.png）。

## 7. 截图与日志证据（evidence/ios-native-s2/device/）
- device-screen-r1-round0.png / -mid.png / -final.png：**整改前**（h=834 素材撑爆占位）
- device-screen-r1-diag.png：诊断运行状态
- device-screen-r1-run3-final.png：**整改后单条页终态**（h=326、五区同屏、日志区 5 轮全绿）
- device-screen-r1-feed8.png：**信息流 4/4 曝光**
- device-console-10..22.log：run1/run2/run3/diag/信息流 run4-run8 全程控制台
- s2-r1-full-regression.log + build/s2-r1-fulltest.xcresult：全量模拟器回归
- 视图树 dump + hitTest 前后对比：device-console-12.log（修复前 nil）与 device-console-13.log（修复后全命中）

## 8. 测试与回归
- 新增 `testRevenueDeliveredThroughRenderingAndRenderedStates`（真机证据驱动：Rendered 态收益必须交付；MaterialReady/Rendering/Rendered 交付、窗口外丢弃；含 nil-slots 强引用持握的 harness 复用）；
- 全量模拟器回归（S2 同命令同参数重跑）：**8 套件全部 passed、用例级 0 failed**（log 中 73 started / 0 failed；含新增用例）；
- 执行器总判定仍为 TEST FAILED（exit 65）= S2 已记录的执行器 BLOCKED 同因（诊断收集器的 xcrun 无 simctl + Xcode 26 rsync script-sandbox deny，需 ENABLE_USER_SCRIPT_SANDBOXING=NO + PATH shim + 沙箱豁免运行；xcresult testNodes 为空），实质结果以套件级/用例级日志为准——按任务书口径如实披露，不粉饰为 TEST SUCCEEDED。

## 9. 包体复核（R18）
- TK 候选（S1+S2+R1 全部自渲染）vs 已发布 1.1.1：**ΔTOTAL=+813,870B**；
- TB 候选 vs 已发布：**ΔTOTAL=+365,654B**（公共层+收益窗口修复；Binder 为 TK 专有）;
- 远小于 30MB 门槛（30,000,000B）；构建后已 `git checkout -- flame_sdk_ios.xcframework/ tb/` 恢复正式字节并验 SHA（TK fda79093 / TB bfbd044e）。

## 10. R01–R20 门禁
| 门禁 | 内容 | 结果 |
|---|---|---|
| R01 | 复现整改前布局缺陷 | ✅ h=834 素材撑爆占位（截图） |
| R02 | 视图树审计根因 | ✅ 1280 越界树 + hitTest nil |
| R03 | 根视图钉回容器边界 | ✅ root-pin 约束（SDK Binder） |
| R04 | 状态语义（Rendered≠曝光） | ✅ 状态卡八态 + 独立"渲染提交成功/SDK 正式曝光" |
| R05/R06 | 素材不越界+插槽可达 | ✅ h=326；hitTest 四点全命中 |
| R07 | 关闭钮可达+语义 | ⚠️ 可达性✅；实击转 S3 |
| R08 | onAdClosed 恰一次 | ✅ 模拟器套件锁定语义；实击转 S3 |
| R11 | ≥5 轮稳定曝光+收益 | ✅ run3 5/5（含收益交付 5/5） |
| R12 | 信息流同步修复 | ✅ 4/4 槽位曝光（此前从未跑通）信息流曝光链 |
| R13 | 动态高度机制（非固定高度 hack） | ✅ intrinsic→Published→frame 链路 |
| R14/R15 | 测试与回归 | ✅ +1 用例；8 套件 0 failed；执行器 BLOCKED 如实披露 |
| R18 | 双线构建+字节恢复+包体 | ✅ TK +813,870B / TB +365,654B；fda79093/bfbd044e 已恢复 |
| R19 | 证据归档 | ✅ 截图 6 张+console 10..22+回归 log/xcresult |
| R20 | 双仓提交推送 | ✅ 见 §11 |
| R16/R17 | — | ✅ 见 §3/§7（日志区/诊断机制） |
| R09/R10 | — | ✅ 并入 §4/§5 |

## 10.x 遗留披露
- 点击/关闭**实击**（人工点按链路）转 S3；本会话用户明确不点按，idb 物理设备不可用；
- 酷盈（kuying）网络组件的"摇动或点击后跳转三方"overlay 与宿主 CTA 在横版素材上有视觉重叠（酷盈 SDK 内部交互提示，非 Flame/Taku 布局缺陷；hitTest 证明宿主 CTA 仍可达）；
- Taku 自身"广告"角标与宿主"广告"字样并存（网络层自带）——合规无冲突；
- demo tryBind 门控日志保留（每次 updateUIView 一行，验收后可关）;
- `SELF_RENDER_DIAG=1` 自动视图诊断机制保留为常驻能力。
