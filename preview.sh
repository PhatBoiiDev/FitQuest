#!/bin/bash
# Rebuild FitQuest and relaunch it on the booted simulator so you can see the
# latest work in progress. Usage: ./preview.sh [device-name]
set -e

DEVICE="${1:-iPhone 15}"
BUNDLE_ID="com.PhatBoii.fitquest"
cd "$(dirname "$0")"

echo "▸ Building…"
xcodebuild build \
  -project FitQuest.xcodeproj \
  -scheme FitQuest \
  -destination "platform=iOS Simulator,name=$DEVICE" \
  -derivedDataPath build \
  -quiet

APP=$(find build/Build/Products -name "FitQuest.app" -type d | head -1)

echo "▸ Booting $DEVICE (if needed)…"
xcrun simctl boot "$DEVICE" 2>/dev/null || true
open -a Simulator

echo "▸ Installing & launching…"
xcrun simctl install "$DEVICE" "$APP"
xcrun simctl terminate "$DEVICE" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl launch "$DEVICE" "$BUNDLE_ID"
echo "✓ Live in the Simulator."
