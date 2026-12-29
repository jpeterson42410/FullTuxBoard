#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(python3 -c "import json; print(json.load(open('${SCRIPT_DIR}/plasmoid/metadata.json'))['KPlugin']['Version'])")"
OUT="${SCRIPT_DIR}/dist/FullTuxBoard-Plasma-v${VERSION}.plasmoid"

mkdir -p "${SCRIPT_DIR}/dist"
chmod +x "${SCRIPT_DIR}/plasmoid/contents/scripts/"*.py

python3 - <<EOF
import os, zipfile
src = "${SCRIPT_DIR}/plasmoid"
out = "${OUT}"
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
    for dp, _, fns in os.walk(src):
        if "__pycache__" in dp:
            continue
        for f in sorted(fns):
            if f.endswith(".pyc"):
                continue
            full = os.path.join(dp, f)
            zf.write(full, os.path.relpath(full, src))
print(f"Packaged -> {out}")
EOF
