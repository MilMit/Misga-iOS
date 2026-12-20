"""Build three independent flat APT repositories under dist/sileo."""
import datetime
import email.utils
import gzip
import hashlib
import html
import lzma
from pathlib import Path
import shutil
import subprocess
base = Path('dist/sileo')
for suite, flavor in [('legacy','12-ARM64-Rootful'),('rootful','Rootful'),('rootless','Rootless')]:
    dest = base/suite
    dest.mkdir(exist_ok=True,parents=True)
    deb = Path(f'dist/Misga-iOS-{flavor}.deb')
    output = dest/deb.name
    shutil.copyfile(deb, output)
    fields = subprocess.check_output(['dpkg-deb','-f',deb],text=True).strip()
    body = deb.read_bytes()
    arch = subprocess.check_output(['dpkg-deb','-f',deb,'Architecture'],text=True).strip()
    packages = (fields + f'\nFilename: ./{deb.name}\nSize: {len(body)}\nSHA256: {hashlib.sha256(body).hexdigest()}\n\n').encode()
    index = {'Packages':packages,'Packages.gz':gzip.compress(packages,mtime=0),'Packages.xz':lzma.compress(packages)}
    date = email.utils.format_datetime(datetime.datetime.now(datetime.timezone.utc),usegmt=True)
    release = f'Origin: Misga\nLabel: Misga {suite}\nSuite: stable\nCodename: {suite}\nArchitectures: {arch}\nComponents: main\nDate: {date}\nSHA256:\n'
    for name,content in index.items():
        (dest/name).write_bytes(content)
        release += f' {hashlib.sha256(content).hexdigest()} {len(content)} {name}\n'
    (dest/'Release').write_text(release)
    shutil.copyfile('App/Assets.xcassets/AppIcon.appiconset/icon-120.png', dest/'CydiaIcon.png')
    (dest/'index.html').write_text(f'<!doctype html><html lang="en"><meta charset="utf-8"><title>Misga {suite}</title><h1>Misga 1.0.0</h1><p>Offline Persian SMS filtering. {suite} package, {arch}. Physical device verification pending.</p><a href="{html.escape(deb.name)}">Download DEB</a></html>')
