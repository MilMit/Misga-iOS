#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  legacy) input=Legacy; scheme=Rootful; minimum=12.0; prefix=""; name=12-ARM64-Rootful ;;
  rootful) input=Modern; scheme=Rootful; minimum=15.0; prefix=""; name=Rootful ;;
  rootless) input=Modern; scheme=Rootless; minimum=15.0; prefix=/var/jb; name=Rootless ;;
  *) echo 'Usage: Scripts/package-deb.sh legacy|rootful|rootless' >&2; exit 2 ;;
esac
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
apps="$stage$prefix/Applications"
mkdir -p "$apps" "$stage/DEBIAN" dist
tar -xzf "dist/$input-app.tar.gz" -C "$apps"
app="$apps/Misga.app"
test -x "$app/Misga" && test -x "$app/PlugIns/MessageFilter.appex/MessageFilter"
sed "s/@MINIMUM@/$minimum/g" "Jailbreak/$scheme/control" > "$stage/DEBIAN/control"
for script in postinst postrm; do
  mode=-p
  [[ "$script" != postrm ]] || mode=-u
  cat > "$stage/DEBIAN/$script" <<SCRIPT
#!/bin/sh
set -eu
case "\${1:-}" in
  configure|remove|purge)
    if [ -x "$prefix/usr/bin/uicache" ]; then
      "$prefix/usr/bin/uicache" $mode "$prefix/Applications/Misga.app"
    fi
    ;;
esac
SCRIPT
  chmod 755 "$stage/DEBIAN/$script"
done
deb="dist/Misga-iOS-$name.deb"
dpkg-deb --root-owner-group -Zxz --build "$stage" "$stage.deb"
dpkg-deb --info "$stage.deb" >/dev/null
dpkg-deb --contents "$stage.deb" > "$stage.contents"
grep -F "$prefix/Applications/Misga.app/PlugIns/MessageFilter.appex/MessageFilter" "$stage.contents" >/dev/null
mv "$stage.deb" "$deb"
rm -f "$stage.contents"
