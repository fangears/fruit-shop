#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
"${FLUTTER_BIN:-flutter}" build web --release --pwa-strategy=none \
  --web-content-hash --no-web-resources-cdn "$@"

python3 - <<'PY'
import hashlib
import json
from pathlib import Path
from urllib.parse import quote

output = Path('build/web')
version = hashlib.sha256()
files = []
for file in sorted(output.rglob('*')):
    if not file.is_file() or file.suffix in {'.map', '.symbols'}:
        continue
    name = file.relative_to(output).as_posix()
    if name in {'offline_manifest.js', 'shop_offline.js', 'flutter_service_worker.js'}:
        continue
    version.update(name.encode() + b'\0' + hashlib.sha256(file.read_bytes()).digest())
    files.append(quote(name))

manifest = {'version': version.hexdigest(), 'files': files}
(output / 'offline_manifest.js').write_text(
    'self.fruitShopRelease = ' + json.dumps(manifest, separators=(',', ':')) + ';\n',
    encoding='utf-8',
)
PY
