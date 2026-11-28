#!/bin/bash
# build_one.sh <SAMPLE> <PASS_TAG>
set -euo pipefail
S="$1"; P="$2"
W="$(cd "$(dirname "$0")/../.." && pwd)"
H="$W/measurement/hosts/$S"
R="$W/measurement/results"
export DEVELOPER_DIR=/Applications/Xcode_26.0.1.app/Contents/Developer
LOG="$R/logs/$P-$S.log"
mkdir -p "$R/logs" "$R/apps" "$R/ipa" "$R/dd" "$R/metrics"
cd "$H"
if [ -f Podfile ]; then
  xcodegen generate >> "$LOG" 2>&1
  pod install --no-repo-update >> "$LOG" 2>&1
else
  xcodegen generate >> "$LOG" 2>&1
fi
ARGS="-configuration Release -sdk iphoneos ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO -derivedDataPath $R/dd/$S"
if [ -d SizeProbe.xcworkspace ]; then
  xcodebuild -workspace SizeProbe.xcworkspace -scheme SizeProbe $ARGS build >> "$LOG" 2>&1
else
  xcodebuild -project SizeProbe.xcodeproj -scheme SizeProbe $ARGS build >> "$LOG" 2>&1
fi
APP="$R/dd/$S/Build/Products/Release-iphoneos/SizeProbe.app"
test -d "$APP"
rm -rf "$R/apps/$S.app"
cp -R "$APP" "$R/apps/$S.app"
"$W/measurement/scripts/ipa.sh" "$R/apps/$S.app" "$R/ipa/$P-$S.ipa"
python3 "$W/measurement/scripts/measure.py" "$R/apps/$S.app" "$R/ipa/$P-$S.ipa" > "$R/metrics/$P-$S.json"
python3 -c "import json;d=json.load(open('$R/metrics/$P-$S.json'));print('$P-$S ipa_bytes=',d['ipa_bytes'])"
echo "BUILD_ONE OK $P $S"
