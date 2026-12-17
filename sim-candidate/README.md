# sim-candidate — IOS-SIM-S1/S2 模拟器兼容候选产物（未发布）

- tk/ 与 tb/：双线候选 podspec + 候选 xcframework（真机切片=1.2.1 发布字节保留；sim 切片=新构建 dylib fat）
- Podfile-snippet.rb：客户接入片段（模拟器联调必需；真机零影响）
- 消费方式：pod 'flame_sdk_ios', :path => 'sim-candidate/tk/flame_sdk_ios.podspec'（Demo 同款）
- 报告：docs/knowledge/flame_sdk_ios/61、62
