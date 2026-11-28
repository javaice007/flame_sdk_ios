#!/bin/bash
# ipa.sh <app_path> <out_ipa> — normalized deterministic unsigned IPA.
# Normalization: fresh stage copy, uniform mtimes, sorted entry order,
# COPYFILE_DISABLE to avoid AppleDouble ._ files. Content untouched.
set -euo pipefail
APP="$1"; OUT="$2"
ST="$(mktemp -d "${OUT}.stage.XXXXXX")"
mkdir "$ST/Payload"
COPYFILE_DISABLE=1 cp -R "$APP" "$ST/Payload/"
find "$ST/Payload" -exec touch -t 202601010000.00 {} + 2>/dev/null || true
(
  cd "$ST"
  find Payload -print | LC_ALL=C sort | COPYFILE_DISABLE=1 zip -q -X -@ "$OUT"
)
rm -rf "$ST"
echo "IPA written: $OUT"
