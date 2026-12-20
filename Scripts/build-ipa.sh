#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  Legacy) minimum=12.0 ;;
  Modern) minimum=15.0 ;;
  *) echo 'Usage: Scripts/build-ipa.sh Legacy|Modern' >&2; exit 2 ;;
esac
flavor=$1
mkdir -p dist
linker_flags=''
if [[ "$flavor" == Legacy ]]; then
  # iOS 12 dyld requires the classic dyld info load command and cannot read
  # binaries containing only the newer chained fixup metadata.
  linker_flags='-Wl,-no_fixup_chains'
fi
derived="${MISGA_BUILD_ROOT:-$PWD/.build/ios}/$flavor"
xcodebuild -project Misga.xcodeproj -scheme Misga -sdk iphoneos -destination generic/platform=iOS \
  -configuration Release -derivedDataPath "$derived" IPHONEOS_DEPLOYMENT_TARGET="$minimum" \
  ARCHS=arm64 OTHER_LDFLAGS="$linker_flags" CODE_SIGNING_ALLOWED=NO build
app="$derived/Build/Products/Release-iphoneos/Misga.app"
python3 Scripts/verify-bundle.py "$app" "$minimum"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/Payload"
ditto "$app" "$stage/Payload/Misga.app"
output="$PWD/dist/Misga-iOS-$flavor-Unsigned.ipa"
(cd "$stage" && /usr/bin/zip -qry "$stage/archive.ipa" Payload)
unzip -tq "$stage/archive.ipa"
mv "$stage/archive.ipa" "$output"
if [[ "$flavor" == Legacy ]]; then cp "$output" dist/Misga-iOS-Unsigned.ipa; fi
