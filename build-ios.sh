#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export LC_ALL=en_US.UTF-8
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
plutil -lint PocketCodex.xcodeproj/project.pbxproj
mkdir -p build
work=$(mktemp -d "$PWD/build/iphone.XXXXXX")
xcodebuild -project PocketCodex.xcodeproj -target PocketCodex -configuration Release \
  -sdk iphoneos ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  CURRENT_PROJECT_VERSION="${GITHUB_RUN_NUMBER:-1}" \
  SYMROOT="$work/Products" OBJROOT="$work/Intermediates" \
  CONFIGURATION_BUILD_DIR="$work/Device" build
app="$work/Device/PocketCodex.app"
plutil -lint "$app/Info.plist"
test "$(plutil -extract CFBundleSupportedPlatforms.0 raw "$app/Info.plist")" = iPhoneOS
test "$(plutil -extract CFBundleExecutable raw "$app/Info.plist")" = PocketCodex
test -n "$(plutil -extract NSCameraUsageDescription raw "$app/Info.plist")"
test -x "$app/PocketCodex"
xcrun lipo "$app/PocketCodex" -verify_arch arm64
cmp Mobile.html "$app/Mobile.html"
test ! -e "$app/embedded.mobileprovision"
mkdir "$work/Payload"
ditto "$app" "$work/Payload/PocketCodex.app"
(cd "$work" && /usr/bin/zip -qr -X PocketCodex.ipa Payload)
mv "$work/PocketCodex.ipa" build/
cd build
unzip -tq PocketCodex.ipa
shasum -a 256 PocketCodex.ipa | tee PocketCodex.ipa.sha256
