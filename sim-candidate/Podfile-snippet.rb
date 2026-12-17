# Flame SDK 模拟器联调支持 — 官方接入片段 v11（2026-12-17）
# 用法：追加到客户 Podfile 末尾（post_integrate 钩子，CocoaPods >= 1.9）。
# 机制：模拟器链接行=原行令牌级剔除 -ObjC 与 Flame 闭包归属参数后追加 flame+OpenSSL；
#       独立第三方 Pod 链接参数原位保留；修复 CocoaPods copy 脚本残留变量缺陷；
#       注入 Flame 动态切片嵌入（真机零影响）。真机链接行逐字节保留。
# 验证：IOS-SIM-S2 T02（Alamofire 独立 Pod 全链实测）+ SIM-S3（官方 1.2.2 消费实测）。
# v13：并入第三方架构门禁清除（原由 Flame podspec 条件行承担，现片段自足）。
# 详见 docs/knowledge/flame_sdk_ios/62_IOS-SIM-S2-REPORT.md
# ===== Flame SDK 模拟器联调支持（官方片段 v7：依赖闭包保留独立 Pod 参数）=====
post_integrate do |installer|
  require 'set'
  base = File.join(installer.sandbox.root, 'Target Support Files')
  fname = File.directory?(File.join(base, 'flame_sdk_ios_tb')) ? 'flame_sdk_ios_tb' : 'flame_sdk_ios'
  # 1) 从 Podfile.lock 计算 Flame 相关依赖闭包
  related = Set.new(['flame_sdk_ios', 'flame_sdk_ios_tb'])
  lock_path = File.join(installer.sandbox.root, '..', 'Podfile.lock')
  if File.exist?(lock_path)
    deps = {}
    cur = nil
    in_pods = false
    File.readlines(lock_path).each do |line|
      in_pods = true if line.start_with?('PODS:')
      in_pods = false if in_pods && line.start_with?('DEPENDENCIES')
      next unless in_pods
      if (m = line.match(/^ {2}- ([^ (]+)(?: \(([^)]*)\))?:?\s*$/))
        cur = m[1]
        deps[cur] ||= []
      elsif cur && (m2 = line.match(/^ {4}- ([^ (]+)/))
        deps[cur] << m2[1]
      end
    end
    queue = deps.keys.select { |p| related.include?(p) }
    until queue.empty?
      pod = queue.pop
      (deps[pod] || []).each do |d|
        next if related.include?(d)
        related << d
        queue << d
      end
    end
  end
  # 2) Flame 闭包归属名集合（宽提取）：xcframeworks 输入清单 + pod xcconfig 全文中的框架/库/路径名
  closure_names = []
  related.each do |pod|
    names = []
    flist = File.join(base, pod, pod + '-xcframeworks-input-files.xcfilelist')
    if File.exist?(flist)
      File.readlines(flist).each { |l| l.scan(/([A-Za-z0-9_+]{3,})\.xcframework/) { |mm| names << mm[0] } }
    end
    pxc = File.join(base, pod, pod + '.debug.xcconfig')
    if File.exist?(pxc)
      File.readlines(pxc).each do |l|
        l.scan(/([A-Za-z0-9_+]{3,})\.xcframework/) { |mm| names << mm[0] }
        l.scan(/([A-Za-z0-9_+]{3,})\.framework/) { |mm| names << mm[0] }
        l.scan(/-framework "?([^"\s]+)"?/) { |mm| names << mm[0] }
        l.scan(/-l"?([^"\s]+)"?/) { |mm| names << mm[0] }
        l.scan(/\/(?:([A-Za-z0-9_+]{4,}))\b/) { |mm| names << mm[0] }
      end
    end
    names << pod
    names.uniq.each { |n| closure_names << n unless n.nil? || n.empty? }
  end
  closure_names = closure_names.uniq
  # 附加剔除清单（普通 vendored framework 无 xcframeworks 文件清单，闭包提取不可达）：
  # S0/S2 实测无 arm64-sim 切片或仅真机切片的框架（版本绑定 1.2.2 依赖矩阵）
  extra_missing = %w[
    WindSDK WindFoundation BaiduMobAdSDK GDTMobSDK Tquic
    AnyThinkGDTAdapter AnyThinkSigmobAdapter WindMillBaiduAdapter WindMillMTGAdapter
  ]
  closure_names += extra_missing
  closure_names = closure_names.uniq
  # 3) 聚合 xcconfig：真机行=原样；模拟器行=令牌级过滤（整令牌丢弃，杜绝子串碰撞）
  Dir.glob(File.join(base, 'Pods-*', '*.xcconfig')).each do |f|
    next unless File.basename(f) =~ /\.(debug|release)\.xcconfig$/
    c = File.read(f)
    # 门禁清除（第三方 podspec 注入的 arm64-sim 排除/判非法，S0 实测矩阵）
    c = c.gsub(/^EXCLUDED_ARCHS\[sdk=iphonesimulator\*\] = arm64\n/, '')
    c = c.gsub(/^VALID_ARCHS\[sdk=iphonesimulator\*\] = x86_64\n/, '')
    if (m = c.match(/^OTHER_LDFLAGS = (.*)$/))
      full = m[1]
      kept = []
      full.split(/ (?=-)/).each do |tok|
        t = tok.strip
        next if t.empty?
        next if t == '-ObjC'
        if t =~ /(?:^|\s)(?:-framework|-l)"?([^"]+)"?\s*$|^-(?:framework|l) "?([^"]+)"?$/
          val = Regexp.last_match(1) || Regexp.last_match(2)
          next if val && closure_names.include?(val)
        end
        kept << t
      end
      sim = (kept.join(' ') + " -framework flame_sdk_ios -framework OpenSSL").strip
      c = c.gsub(/^OTHER_LDFLAGS\[sdk=iphonesimulator\*\] = .*\n/, '')
      c = c.gsub(/^OTHER_LDFLAGS = .*\n/, "OTHER_LDFLAGS[sdk=iphoneos*] = #{full}\nOTHER_LDFLAGS[sdk=iphonesimulator*] = #{sim}\n")
      File.write(f, c)
    end
  end
  # 4) copy 脚本残留变量修复
  Dir.glob(File.join(base, '*', '*-xcframeworks.sh')).each do |f|
    c = File.read(f)
    needle = 'select_slice "${basepath}" "${paths[@]}"'
    if c.include?(needle) && !c.include?("SELECT_SLICE_RETVAL=\"\"\n    local")
      File.write(f, c.gsub(needle, "SELECT_SLICE_RETVAL=\"\"\n    #{needle}"))
    end
  end
  # 5) 嵌入：filelist 补行 + install_framework 注入（平台守卫）
  Dir.glob(File.join(base, 'Pods-*', 'Pods-*-frameworks-*-input-files.xcfilelist')).each do |f|
    c = File.read(f)
    line = "${PODS_XCFRAMEWORKS_BUILD_DIR}/#{fname}/flame_sdk_ios.framework/flame_sdk_ios"
    unless c.include?(line)
      File.open(f, 'a') { |io| io.write((c.end_with?("\n") ? '' : "\n") + line + "\n") }
    end
  end
  Dir.glob(File.join(base, 'Pods-*', 'Pods-*-frameworks-*-output-files.xcfilelist')).each do |f|
    c = File.read(f)
    line = '${TARGET_BUILD_DIR}/${FRAMEWORKS_FOLDER_PATH}/flame_sdk_ios.framework'
    unless c.include?(line)
      File.open(f, 'a') { |io| io.write((c.end_with?("\n") ? '' : "\n") + line + "\n") }
    end
  end
  Dir.glob(File.join(base, 'Pods-*', 'Pods-*-frameworks.sh')).each do |f|
    c = File.read(f)
    needle = 'install_framework "${PODS_XCFRAMEWORKS_BUILD_DIR}/OpenSSL-Universal/OpenSSL.framework"'
    inject = "install_framework \"${PODS_XCFRAMEWORKS_BUILD_DIR}/#{fname}/flame_sdk_ios.framework\""
    guard_open = 'if [[ "${EFFECTIVE_PLATFORM_NAME}" == *"-iphonesimulator" ]]; then'
    if c.include?(needle) && !c.include?(inject)
      File.write(f, c.gsub(needle, needle + "\n  " + guard_open + "\n  " + inject + "\n  fi"))
    end
  end
end
