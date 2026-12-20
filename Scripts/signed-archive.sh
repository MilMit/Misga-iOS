#!/usr/bin/env bash
# Use profiles and identity already provisioned in the build keychain.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${TEAM_ID:?}" "${APP_PROFILE:?}" "${EXT_PROFILE:?}" "${SIGN_IDENTITY:?}" "${EXPORT_METHOD:?}"
case "$EXPORT_METHOD" in development|debugging|ad-hoc|release-testing|app-store|app-store-connect) ;; *) exit 2 ;; esac
bundle_id=${MISGA_BUNDLE_ID:-net.milmit.misga}
minimum=${MINIMUM_OS:-12.0}
mkdir -p dist
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
export bundle_id
python3 - "$stage/options.plist" <<'PY'
import os, plistlib, sys
b = os.environ['bundle_id']
with open(sys.argv[1],'wb') as f:
    plistlib.dump(dict(method=os.environ['EXPORT_METHOD'],teamID=os.environ['TEAM_ID'],signingStyle='manual',
                       signingCertificate=os.environ['SIGN_IDENTITY'],provisioningProfiles={b:os.environ['APP_PROFILE'],b+'.messagefilter':os.environ['EXT_PROFILE']}),f)
PY
xcodebuild -project Misga.xcodeproj -scheme Misga -configuration Release -destination generic/platform=iOS \
  -archivePath "$stage/Misga.xcarchive" IPHONEOS_DEPLOYMENT_TARGET="$minimum" DEVELOPMENT_TEAM="$TEAM_ID" \
  MISGA_BUNDLE_ID="$bundle_id" MISGA_APP_GROUP="${MISGA_APP_GROUP:-group.$bundle_id}" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$SIGN_IDENTITY" MISGA_HOST_PROFILE="$APP_PROFILE" MISGA_EXTENSION_PROFILE="$EXT_PROFILE" archive
xcodebuild -exportArchive -archivePath "$stage/Misga.xcarchive" -exportOptionsPlist "$stage/options.plist" -exportPath "$stage/export"
test -s "$stage/export/Misga.ipa"
cp "$stage/export/Misga.ipa" dist/Misga-iOS-Signed.ipa
