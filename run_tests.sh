#!/bin/bash
# S3-R3：TK/TB 双线独立测试入口（固化可重复执行）
# 用法: ./run_tests.sh tk|tb [round]
set -e
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode_26.0.1.app}"
LINE="${1:-tk}"
ROUND="${2:-1}"
DEST="platform=iOS Simulator,id=0AF6E901-BD74-4E0C-9B19-0A03468D2F06"
DD="build/test-${LINE}-r${ROUND}"
XCR="build/test-${LINE}-r${ROUND}.xcresult"
LOG="build/test-${LINE}-r${ROUND}.log"

rm -rf "$DD" "$XCR"

TK_EXTRA='EXCLUDED_SOURCE_FILE_NAMES=Tb*.*\ FlameTBProvider.*|GCC_PREPROCESSOR_DEFINITIONS=$(inherited)\ COCOAPODS=1\ FLAME_BUILD_TK=1'
TB_EXTRA='EXCLUDED_SOURCE_FILE_NAMES=At*.*\ FlameTKProvider.*|GCC_PREPROCESSOR_DEFINITIONS=$(inherited)\ COCOAPODS=1\ FLAME_BUILD_TB=1'

if [ "$LINE" = "tk" ]; then
  echo "=== TK round $ROUND ==="
  xcodebuild test -workspace flame_sdk_ios.xcworkspace -scheme flame_sdk_ios \
    -destination "$DEST" -derivedDataPath "$DD" -resultBundlePath "$XCR" \
    CODE_SIGNING_ALLOWED=NO ENABLE_USER_SCRIPT_SANDBOXING=NO ENABLE_CODE_COVERAGE=NO \
    EXCLUDED_SOURCE_FILE_NAMES='Tb*.* FlameTBProvider.*' \
    'GCC_PREPROCESSOR_DEFINITIONS=$(inherited) COCOAPODS=1 FLAME_BUILD_TK=1' \
    2>&1 | tee "$LOG"
else
  echo "=== TB round $ROUND ==="
  xcodebuild test -workspace flame_sdk_ios.xcworkspace -scheme flame_sdk_ios \
    -destination "$DEST" -derivedDataPath "$DD" -resultBundlePath "$XCR" \
    CODE_SIGNING_ALLOWED=NO ENABLE_USER_SCRIPT_SANDBOXING=NO ENABLE_CODE_COVERAGE=NO \
    EXCLUDED_SOURCE_FILE_NAMES='At*.* FlameTKProvider.*' \
    'GCC_PREPROCESSOR_DEFINITIONS=$(inherited) COCOAPODS=1 FLAME_BUILD_TB=1' \
    -only-testing:flame_sdk_iosTests/NativeSlotValidationTests \
    -only-testing:flame_sdk_iosTests/flame_sdk_iosTests \
    -only-testing:flame_sdk_iosTests/NativeSelfRenderFactoryTests/testCapabilityIsNoOnTKAfterInitialization \
    -only-testing:flame_sdk_iosTests/NativeSelfRenderFactoryTests/testCapabilityIsNoOnTBAfterInitialization \
    -only-testing:flame_sdk_iosTests/NativeSelfRenderFactoryTests/testFactoryOnTBReturnsNilWithExactlyOne14003 \
    -only-testing:flame_sdk_iosTests/NativeSelfRenderFactoryTests/testFactoryBeforeInitializationReturnsNilAndReports14000 \
    -only-testing:flame_sdk_iosTests/NativeSelfRenderFactoryTests/testFactoryWithUnknownPlacementReports14004 \
    2>&1 | tee "$LOG"
fi

RC=$?
PASSED=$(grep -cE "Test Case .*' passed" "$LOG" 2>/dev/null || echo 0)
FAILED=$(grep -cE "Test Case .*' failed" "$LOG" 2>/dev/null || echo 0)
RESTARTS=$(grep -cE "Restarting" "$LOG" 2>/dev/null || echo 0)
echo ""
echo "=== SUMMARY line=$LINE round=$ROUND exit=$RC ==="
echo "passed=$PASSED failed=$FAILED restarts=$RESTARTS xcresult=$XCR"
exit $RC
