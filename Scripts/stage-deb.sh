#!/usr/bin/env bash
# Run on macOS. Input is the verified device IPA. Use Apple's ad hoc bundle signature.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in Legacy) minimum=12.0 ;; Modern) minimum=15.0 ;; *) exit 2 ;; esac
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
unzip -q "dist/Misga-iOS-$1-Unsigned.ipa" -d "$temp"
app="$temp/Payload/Misga.app"
extension="$app/PlugIns/MessageFilter.appex"
python3 Scripts/verify-bundle.py "$app" "$minimum"
group=$(/usr/libexec/PlistBuddy -c 'Print :MisgaAppGroup' "$app/Info.plist")
python3 - "$group" "$temp/group.plist" <<'PY'
import plistlib,sys
with open(sys.argv[2],'wb') as f: plistlib.dump({'com.apple.security.application-groups':[sys.argv[1]]}, f)
PY
for library in "$app"/Frameworks/*.dylib; do
  [[ ! -e "$library" ]] || codesign --force --sign - --timestamp=none "$library"
done
for bundle in "$extension" "$app"; do
  codesign --force --sign - --timestamp=none --entitlements "$temp/group.plist" "$bundle"
  codesign --verify --strict "$bundle"
  codesign -d --xml --entitlements - "$bundle" > "$temp/check.plist"
  python3 - "$group" "$temp/check.plist" <<'PY'
import plistlib,sys
with open(sys.argv[2],'rb') as f: assert plistlib.load(f)['com.apple.security.application-groups']==[sys.argv[1]]
PY
done
COPYFILE_DISABLE=1 tar -czf "dist/$1-app.tar.gz" -C "$temp/Payload" Misga.app
