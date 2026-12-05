#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
apk_name=fruit-shop-0.2.1.apk
apk_filename=
if [[ -f "dist/$apk_name" ]]; then
  apk_filename=$apk_name
fi
"${FLUTTER_BIN:-flutter}" build web --release --pwa-strategy=none \
  --web-content-hash --no-web-resources-cdn \
  --dart-define="FRUIT_SHOP_ANDROID_APK=$apk_filename" "$@"

python3 - <<'PY'
import hashlib
import json
from pathlib import Path
from urllib.parse import quote

output = Path('build/web')
index = output / 'index.html'
html = index.read_text(encoding='utf-8')
for animal in ('cat', 'dog', 'rabbit'):
    asset = f'assets/assets/pets/{animal}1.webp'
    if not (output / asset).is_file():
        parent = output / Path(asset).parent
        matches = list(parent.glob(f'{animal}1.*.webp'))
        if len(matches) != 1:
            raise SystemExit(f'Expected one built image for {asset}, found {len(matches)}')
        html = html.replace(f'src="{asset}"', f'src="{matches[0].relative_to(output).as_posix()}"')
index.write_text(html, encoding='utf-8')

version = hashlib.sha256()
files = []
for file in sorted(output.rglob('*')):
    if not file.is_file() or file.suffix in {'.map', '.symbols'}:
        continue
    name = file.relative_to(output).as_posix()
    if name.startswith('downloads/') or name in {
        'offline_manifest.js', 'shop_offline.js', 'flutter_service_worker.js',
    }:
        continue
    version.update(name.encode() + b'\0' + hashlib.sha256(file.read_bytes()).digest())
    files.append(quote(name))

manifest = {'version': version.hexdigest(), 'files': files}
(output / 'offline_manifest.js').write_text(
    'self.fruitShopRelease = ' + json.dumps(manifest, separators=(',', ':')) + ';\n',
    encoding='utf-8',
)
PY

if [[ -f "dist/$apk_name" ]]; then
  install -d build/web/downloads
  install -m 0644 "dist/$apk_name" build/web/downloads/
fi
