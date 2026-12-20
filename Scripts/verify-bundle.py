"""Audit the actual Release/device binaries, nested bundle metadata and Swift runtime."""
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys
app = Path(sys.argv[1])
minimum = sys.argv[2]
extension = app / 'PlugIns/MessageFilter.appex'
def inspect(bundle):
    info = plistlib.loads((bundle/'Info.plist').read_bytes())
    assert info['MinimumOSVersion'] == minimum, info
    assert info['CFBundleShortVersionString'] == '1.0.2' and info['CFBundleVersion'] == '3'
    binary = bundle/info['CFBundleExecutable']
    assert subprocess.check_output(['xcrun','lipo','-archs',binary],text=True).strip() == 'arm64'
    version = subprocess.check_output(['xcrun','vtool','-show-build',binary],text=True)
    assert re.search(r'platform\s+IOS\b',version) and re.search(r'minos\s+'+re.escape(minimum)+r'\b',version),version
    load_commands = subprocess.check_output(['otool','-l',binary],text=True)
    if float(minimum) < 13:
        assert 'cmd LC_DYLD_INFO_ONLY' in load_commands or 'cmd LC_DYLD_INFO\n' in load_commands, 'Legacy dyld info is missing'
        assert 'cmd LC_DYLD_CHAINED_FIXUPS' not in load_commands
    deps = subprocess.check_output(['otool','-L',binary],text=True)
    for line in deps.splitlines()[1:]:
        path = line.strip().split(' (')[0]
        assert path.startswith(('/System/Library/','/usr/lib/','@rpath/')),path
        if path.startswith('@rpath/') and 'weak)' not in line:
            assert (app/'Frameworks'/Path(path).name).is_file(),path
    assert json.loads((bundle/'Misga-Rules.json').read_text())['schema'] == 1
    return info,deps
host,_ = inspect(app)
plugin,deps = inspect(extension)
assert plugin['CFBundleIdentifier'] == host['CFBundleIdentifier']+'.messagefilter'
assert plugin['MisgaAppGroup'] == host['MisgaAppGroup']
assert plugin['NSExtension']['NSExtensionPointIdentifier'] == 'com.apple.identitylookup.message-filter'
assert plugin['NSExtension']['NSExtensionPrincipalClass'].endswith('.MessageFilterExtension')
assert 'IdentityLookup.framework' in deps
assert (app/'fa.lproj/Localizable.strings').stat().st_size > 0
assert (app/'rules-public.x963').stat().st_size == 65
print('Verified app and embedded IdentityLookup extension:',host['CFBundleIdentifier'],minimum,'arm64')
