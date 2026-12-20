"""Sign release metadata using the maintainer's external P-256 key."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument('key')
parser.add_argument('--notes', required=True)
parser.add_argument('--rules', type=Path, default=Path('Rules/Misga-Rules.json'))
args = parser.parse_args()
data = args.rules.read_bytes()
pack = json.loads(data)
payload = json.dumps(dict(schema=pack['schema'], version=pack['version'], minimumApp='1.0.0',
                          sha256=hashlib.sha256(data).hexdigest(), changelog=args.notes),
                     ensure_ascii=False, separators=(',', ':')).encode()
signature = subprocess.run(['openssl','dgst','-sha256','-sign',args.key], input=payload, capture_output=True, check=True).stdout
manifest = {k: base64.b64encode(v).decode() for k, v in [('payload', payload), ('signature', signature)]}
args.rules.with_name('Misga-Rules-Manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
