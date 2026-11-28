# S5 候选构建 worktree manifest

- worktree realpath: /Users/khj/zcode-work/worktrees/flame_ios_sdk-0e13a2b4/s5-release-candidate
- 归属任务: IOS-NATIVE-S5（正式发布候选构建 + IPA 包体测量）
- commit: 54aae29 (feature/ios-taku-native-self-render)
- 创建时间: 2026-11-29 00:4x
- 用途: 隔离构建 tk-static/tb-static 候选 XCFramework（避免脚本覆盖主仓根目录被跟踪的正式产物）
- 创建者: ZCode S5 会话
- 是否可弃: 待 S5 收口后按 worktree 清理门禁评估（初值 false）
- 收口方式: 确认无唯一资产后 git worktree remove
