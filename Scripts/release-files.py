"""Check required nonempty release inputs, create SBOM and verify output checksums."""
from pathlib import Path
import hashlib
import json
import shutil
import uuid
import zipfile
root = Path('dist')
for name in ['Misga-Rules.json','Misga-Rules-Manifest.json']:
    shutil.copyfile(Path('Rules')/name,root/name)
shutil.copyfile('RELEASE_NOTES.md',root/'RELEASE_NOTES.md')
names = ['Misga-iOS-Legacy-Unsigned.ipa','Misga-iOS-Modern-Unsigned.ipa','Misga-iOS-Unsigned.ipa',
         'Misga-iOS-12-ARM64-Rootful.deb','Misga-iOS-Rootful.deb','Misga-iOS-Rootless.deb',
         'Misga-Rules.json','Misga-Rules-Manifest.json','RELEASE_NOTES.md']
for name in names:
    if not (root/name).stat().st_size: raise ValueError(name)
components = []
seen = set()
for flavor in ['Legacy','Modern']:
    with zipfile.ZipFile(root/f'Misga-iOS-{flavor}-Unsigned.ipa') as z:
        if z.testzip(): raise ValueError('Invalid IPA')
        for path in sorted(z.namelist()):
            if path.endswith('.dylib') or path.endswith('/MessageFilter') or path.endswith('app/Misga'):
                digest = hashlib.sha256(z.read(path)).hexdigest()
                if digest in seen: continue
                seen.add(digest)
                name = Path(path).name
                component = dict(type='library' if name.endswith('.dylib') else 'application',name=name,
                                 hashes=[dict(alg='SHA-256',content=digest)])
                component['bom-ref']=digest
                if name.endswith('.dylib'): component['supplier']=dict(name='Apple')
                else: component.update(version='1.0.0',licenses=[dict(license=dict(id='GPL-3.0-only'))])
                components.append(component)
rule_hash=hashlib.sha256((root/'Misga-Rules.json').read_bytes()).hexdigest()
components.append(dict(type='data',name='Misga Rules',version=json.loads((root/names[6]).read_text())['version'],
                       hashes=[dict(alg='SHA-256',content=rule_hash)]))
bom=dict(bomFormat='CycloneDX',specVersion='1.6',version=1,serialNumber='urn:uuid:'+str(uuid.uuid4()),
         metadata=dict(component=dict(type='application',name='Misga-iOS',version='1.0.0')),components=components)
(root/'SBOM.json').write_text(json.dumps(bom,indent=2)+'\n')
names.append('SBOM.json')
index = root/'sileo'
with zipfile.ZipFile(root/'Misga-Sileo.zip','w',zipfile.ZIP_DEFLATED) as archive:
    for suite in ['legacy','rootful','rootless']:
        assert (index/suite/'Release').is_file() and (index/suite/'Packages').is_file()
        for file in sorted((index/suite).iterdir()):
            archive.write(file,file.relative_to(index))
names.append('Misga-Sileo.zip')
(root/'SHA256SUMS.txt').write_text(''.join(hashlib.sha256((root/name).read_bytes()).hexdigest()+'  '+name+'\n' for name in names))
