#!/usr/bin/env bash
# Сборка неподписанного IPA «СкайГрам» (SkyGram) на macOS (Xcode + XcodeGen).
set -euo pipefail

cd "$(dirname "$0")"

xcodegen generate --spec project-skygram.yml

xcodebuild \
  -project SkyGram.xcodeproj \
  -scheme SkyGram \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build

APP="build/Build/Products/Release-iphoneos/SkyGram.app"
test -d "$APP"
test -f "$APP/SkyGramTheme/skygram.js"
test -f "$APP/red-weather.wav"

rm -rf Payload SkyGram-unsigned.ipa
mkdir Payload
cp -R "$APP" Payload/
zip -qry SkyGram-unsigned.ipa Payload
rm -rf Payload

echo "Готово: SkyGram-unsigned.ipa"
ls -lh SkyGram-unsigned.ipa
