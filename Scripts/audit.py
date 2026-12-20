"""Audit dependency declarations, resources, privacy boundary and pinned workflow actions."""
import json
from pathlib import Path
import plistlib
import re
import subprocess
rules = Path('Rules/Misga-Rules.json')
original = rules.read_bytes()
subprocess.run(['python3','Scripts/migrate_rules.py'], check=True)
assert rules.read_bytes() == original, 'Baseline disagrees with retained upstream'
pack = json.loads(original)
ids = [r['id'] for r in pack['rules']]
assert len(set(ids)) == len(ids) and all(r['schema']==1 for r in pack['rules'])
for directory in ['App','MessageFilterExtension']:
    ent = plistlib.loads(Path(directory,'Misga.entitlements').read_bytes())
    assert ent == {'com.apple.security.application-groups':['$(MISGA_APP_GROUP)']}
ext = Path('MessageFilterExtension')
assert 'NSExtensionAttributes' not in plistlib.loads((ext/'Info.plist').read_bytes())['NSExtension']
assert all('URLSession' not in f.read_text() for f in [*ext.glob('*.swift'),*Path('SharedCore').glob('*.swift')])
assert 'package(url:' not in Path('Package.swift').read_text().replace(' ','')
assert 'XCRemoteSwiftPackageReference' not in Path('Misga.xcodeproj/project.pbxproj').read_text()
for f in Path('.github/workflows').glob('*.yml'):
    for action in re.findall(r'uses:\s*([^\s]+)',f.read_text()):
        assert re.search(r'@[a-f0-9]{40}$',action),action
for f in subprocess.check_output(['git','ls-files','-z']).decode().split('\0'):
    if f and not f.startswith('Upstream/'):
        assert not f.endswith(('.p12','.mobileprovision','private.pem')),f
print('Verified rule migration, entitlements, offline extension sources, dependency declarations and workflow action pins.')
