# 45 · IOS-NATIVE-S2-R2 报告：真机人工交互验收（批次 A/B + A-FIX + B-UI 系列）

| 项 | 值 |
|---|---|
| 阶段 | IOS-NATIVE-S2-R2（单条+信息流真机人工验收 + 三轮整改） |
| 日期 | 2026-11-28 |
| SDK | feature/ios-taku-native-self-render @ **4727cae**（R2 期间 SDK 唯一变更=A-FIX 统一关闭，已回归） |
| Demo | feature/ios-taku-native-self-render-demo @ **761feed** |
| 基线 | release/ios-dual-line @ bf29abc 三方未动；未发布、未进 S3 |
| 测试位 | q34584612782（负责人中途将广告位"并请求数"配置 1→4，约 30 分钟生效） |
| 设备/人 | iPhone 16 Pro 真机，负责人实际操作；我方环境/日志/判定 |

## 1. 批次 A：单条页人工验收（全部 PASS）
| 编号 | 项 | 结果 |
|---|---|---|
| A01 | 布局与首次曝光 | PASS（全链 0.9s：load→素材→bind→渲染→收益(exact CNY)→onAdShow；目视七项确认） |
| A02 | 点击及跳转 | PASS（onAdClicked 恰一次 → App Store，无崩溃） |
| A03 | 落地页返回 | PASS（返回不触发 onAdClosed；detailClosed 语义正确） |
| A04 | 用户关闭 | PASS（详见 A-FIX：统一关闭后纯图文/单图/视频全素材 onAdClosed 恰一次，零误点击） |
| A05 | 关闭后重载 | PASS（多轮素材切换/无残留/高度自适应/实例隔离） |
| A06 | 视频事件 | PASS_WITH_DISCLOSURE（画面正常播完；onAdVideoStart/End 全程 0 次=平台限制 NOT_RUN） |
| A07 | 主动解绑及销毁 | PASS（均不伪造 onAdClosed；销毁后回调隔离丢弃） |

## 2. A-FIX：SDK 级统一关闭（负责人否决双路径方案后的专项）
详见 44 号报告。要点：Impl 单入口（PLATFORM_CLOSE/FLAME_USER_CLOSE→onAdClosed 恰一次）+ Binder Flame 受管 ✕ 手势 require-fail 仲裁（不移除第三方手势）+ Demo 零关闭兼容逻辑。9 用例新增，全量回归 9 套件 82 started/0 failed；TK/TB 双线构建+符号隔离 ✓。

## 3. 批次 B：信息流人工验收
前置：B-UI/R1/R2 三轮视觉整改（白卡体系/五区架构/诊断外置/媒体探针/避让布局/退出可靠性——三轮均负责人截图驱动，细节见 git log 8240398→43f3b9d→870419f→f6adf3c→4a2083b→761feed）。
| 编号 | 项 | 结果 |
|---|---|---|
| B01 | 四槽双布局多实例展示 | PASS（Feed-1..4 独立实例，横版+大图两布局，真实回调计数） |
| B02 | 滚动及动态布局 | PASS（负责人实测流畅/内容保持/0 错误/无重复曝光） |
| B03 | 指定广告点击跳转 | PASS（Feed-2 CTA → 京东跳转 → 返回，归属正确） |
| B04 | 关闭及占位折叠 | PASS（四槽 ×4 全走 onAdClosed→折叠→自然上移，截图存证） |
| B05 | 另一布局关闭 | PASS（横版+大图两种宿主布局均验证） |
| B06 | 多实例隔离及页面退出 | PASS（退出 4×destroyed terminal 同步释放；首页正常；重进正常重建） |

## 4. R2 全程发现并修复的缺陷/问题
| # | 层 | 问题 | 修复 |
|---|---|---|---|
| 1 | SDK(A-FIX) | ✕ 关闭被网络手势劫持（酷盈/KS 全卡片规则） | 统一关闭机制（44 号） |
| 2 | SDK(A-FIX) | 收益窗口只认 MaterialReady | 放宽到 MaterialReady/Rendering/Rendered（R1） |
| 3 | Demo(B-UI) | 信息流根视图漏钉容器→组件错位 | 根视图钉回容器 |
| 4 | Demo(B-UI) | FeedSlot.ad weak→实例静默释放 | 强持有 |
| 5 | Demo(B-UI-R2) | 并发重载竞态 Taku offer 缓存（NO_OFFER 2/4） | 错峰重载（+负责人改并请求数=4 根治） |
| 6 | Demo(B-UI-R2) | 自动验收封面 .constant 绑定→无法退出 | 真 @State 绑定 |
| 7 | Demo(B-UI-R2) | 系统工具栏返回钮偶发不可达（KS 悬浮球漂移） | 页内 44pt 返回钮 |
| 8 | Demo(B-UI-R2) | 退出重进永久卡"加载中" | FeedSlot 单例 bindRequested 残留 + 陈旧触发器抢先占死 didBind | load()/destroyAll() 重置（附录 6.x） |

## 5. 未决事项（如实披露）
1. 横版媒体白屏：探针两例实锤=特定创意网络侧未投递媒体内容（内部子树空）；**待复现确认**口径保留，探针永久固化；
2. KS 激励视频"奖励弹窗"：来源=KS 播放器受管组件；真实关闭/滚动影响 **PARTIAL**（未再取得同类创意，待复验）；
3. 酷盈摇动提示：创意级配置组件、位置动态漂移——横版紧凑布局标 **PARTIAL**（36pt 动态带避让，厂商横版适配规范待确认）；
4. onAdVideoStart/End 0 次（KS 播放器事件未上报）=平台限制 NOT_RUN；
5. Taku ✕ 手势跨 bind 累积（无功能影响）与 didTapClose 让路后的平台统计影响=厂商待确认；
6. XCTest 执行器 exit-65 BLOCKED 口径保持（9 套件 82 started/0 failed 实质全绿）。

## 6. Git 状态
- SDK：4727cae（工作区干净，正式字节 fda79093/bfbd044e 已恢复）
- Demo：761feed（p1logs/ 负责人自持目录除外，干净）
- 基线 bf29abc 三方未动

## 6.x 附录（S3 开工对账补录，2026-11-28）

本报告正文记录的 Git 基线（SDK 4727cae / Demo 761feed）为报告撰写时点；收口后、S3 开工前发生一次补充修复，对账如下：

- **Demo 761feed → 3a84082「S2-R2 re-entry bind deadlock root cause」**：修复"退出重进后永久卡加载中"——FeedSlot 为跨页面单例，bindRequested 残留 true 使陈旧触发器在重进后素材未就绪时抢先绑定（此刻 ad/material 仍为 nil），占死新 Coordinator 的 didBind，真素材到达后被门禁永久挡死。修复 = load()/destroyAll() 重置 bindRequested。
- **复验证据**（device-console-47.log）：退出→重进两轮对账 8 load / 8 render / 8 show / 4 destroyed / 0 error。
- **最终 HEAD**：SDK 0548e60（4727cae 为其祖先）；Demo 3a84082。
- **正式产物 SHA 未变**：fda79093 / bfbd044e（本轮零 SDK 产物变更）。
- Demo adshurge-ios-demo.xcodeproj/project.pbxproj 存在 pod install UUID 漂移（未提交，S3 收口处理）。

## 7. S2 验收建议
宿主自渲染（单条+信息流）在真机人工交互验收中全链达标：加载/素材/绑定/渲染/曝光/收益/点击跳转/返回/统一关闭/折叠/解绑销毁/多实例/页面退出全 PASS；两轮 SDK 通用缺陷修复（收益窗口+统一关闭）均有回归测试与双线构建背书。**建议 S2 通过验收进入 S3**（收益完整实现、视频事件平台确认、实击复验、文档正式化），由负责人批准后开工。
