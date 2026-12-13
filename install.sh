#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Error: xcodegen is required. Install it with: brew install xcodegen" >&2
  exit 1
fi

if ! xcodebuild -version >/dev/null 2>&1; then
  echo "Error: Full Xcode.app is required (not just Command Line Tools)." >&2
  exit 1
fi

echo "Generating Xcode project..."
xcodegen generate

echo "Building Release (Sign to Run Locally)..."
xcodebuild \
  -project SolisWidget.xcodeproj \
  -scheme SolisWidgetApp \
  -configuration Release \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=YES \
  DEVELOPMENT_TEAM="" \
  CONFIGURATION_BUILD_DIR="$SCRIPT_DIR/build/Release" \
  build

echo "Installing /Applications/SolisWidget.app..."
pkill -x SolisWidget 2>/dev/null || true
rm -rf /Applications/SolisWidget.app
cp -R "$SCRIPT_DIR/build/Release/SolisWidget.app" /Applications/SolisWidget.app

/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/SolisWidget.app
pluginkit -a /Applications/SolisWidget.app/Contents/PlugIns/SolisWidgetExtension.appex
pkill -f SolisWidgetExtension 2>/dev/null || true

echo "Done. Launching Solis Widget..."
open /Applications/SolisWidget.app
