#!/bin/bash
# Local Mac builds only. No automatic upload or App Store submission.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { printf '%s\n' "$*" >&2; exit 1; }
mode=${1:-check}
case "$mode" in
  check|archive|ipa|screenshot) ;;
  *) fail 'Choose check, archive, ipa or screenshot.' ;;
esac
[[ "$(uname -s)" == Darwin ]] || fail 'Run this on a Mac with Xcode 26 or later.'
command -v xcodebuild >/dev/null || fail 'Install Xcode first.'
out="$PWD/build"
mkdir -p "$out"
if [[ "$mode" == screenshot ]]; then
  mkdir -p "$out/screenshots"
  xcrun simctl io "${SIMULATOR_UDID:-booted}" screenshot "$out/screenshots/Clawberry-$(date +%Y%m%d-%H%M%S).png"
  exit
fi
xcodebuild -version
sdk=$(xcrun --sdk iphoneos --show-sdk-version)
[[ "${sdk%%.*}" -ge 26 ]] || fail 'Select an Xcode with the iOS 26 SDK or newer.'
plutil -lint Clawberry/Info.plist Clawberry/PrivacyInfo.xcprivacy Clawberry.xcodeproj/project.pbxproj
common=(-project Clawberry.xcodeproj -scheme Clawberry -configuration Release -derivedDataPath "$out/DerivedData")
inspect_app() {
  for item in Web/index.html Clawberry Assets.car PrivacyInfo.xcprivacy Info.plist; do
    [[ -s "$1/$item" ]] || fail "Missing from app bundle — $item"
  done
  cmp Clawberry/Web/index.html "$1/Web/index.html"
  plutil -lint "$1/Info.plist" "$1/PrivacyInfo.xcprivacy"
}
if [[ "$mode" == check ]]; then
  xcodebuild "${common[@]}" -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
  inspect_app "$out/DerivedData/Build/Products/Release-iphonesimulator/Clawberry.app"
  echo 'Simulator compilation and bundle checks passed.'
  exit
fi
[[ "${TEAM_ID:-}" =~ ^[A-Z0-9]{10}$ ]] || fail 'Set TEAM_ID to your 10-character Apple Developer Team ID.'
[[ "${BUNDLE_ID:-}" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]] || fail 'Set BUNDLE_ID to your registered bundle identifier.'
[[ "${BUILD_NUMBER:-2}" =~ ^[1-9][0-9]*$ ]] || fail 'BUILD_NUMBER must be a positive integer.'
dest=$(mktemp -d "$out/Release.XXXXXXXX")
archive="$dest/Clawberry.xcarchive"
xcodebuild "${common[@]}" -destination 'generic/platform=iOS' -archivePath "$archive" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM_ID" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-2}" CODE_SIGN_STYLE=Automatic archive
app="$archive/Products/Applications/Clawberry.app"
inspect_app "$app"
codesign --verify --strict --verbose=2 "$app"
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" == "$BUNDLE_ID" ]] || fail 'Bundle ID mismatch.'
echo "Archive saved to $archive"
if [[ "$mode" == ipa ]]; then
  options="$dest/ExportOptions.plist"
  plutil -create xml1 "$options"
  plutil -insert method -string app-store-connect "$options"
  plutil -insert destination -string export "$options"
  plutil -insert signingStyle -string automatic "$options"
  plutil -insert teamID -string "$TEAM_ID" "$options"
  plutil -insert manageAppVersionAndBuildNumber -bool NO "$options"
  xcodebuild -exportArchive -archivePath "$archive" -allowProvisioningUpdates \
    -exportOptionsPlist "$options" -exportPath "$dest/Export"
  test -s "$dest/Export/Clawberry.ipa" || fail "Review the export in $dest/Export."
  unzip -tq "$dest/Export/Clawberry.ipa"
  echo "Signed export saved to $dest/Export/Clawberry.ipa"
fi
