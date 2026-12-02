#!/usr/bin/env bash
# Build the archive that gets sold.  No generated files, no git history, no
# scratch: exactly what a buyer unzips.
#
# The archive is written by hand (stored entries, forward slashes, a leading
# directory) because the two zip writers on a stock Windows box both get
# something wrong for a unix tool: Compress-Archive writes backslashes, and the
# tar that ships with Git cannot write zip at all.
set -euo pipefail
cd "$(dirname "$0")/.."

VER=$(sed -n 's/^readonly VER="\(.*\)"/\1/p' bin/preflight)
[ -n "$VER" ] || { echo "cannot read the version from bin/preflight" >&2; exit 2; }

NAME="preflight-${VER}"
rm -rf dist
mkdir -p "dist/${NAME}/tests/fixtures"

cp bin/preflight "dist/${NAME}/preflight"
cp README.md LICENSE "dist/${NAME}/"
cp tests/run.sh tests/corpus.sh "dist/${NAME}/tests/"
cp tests/fixtures/*.sh "dist/${NAME}/tests/fixtures/"
chmod 0755 "dist/${NAME}/preflight" "dist/${NAME}/tests/run.sh" "dist/${NAME}/tests/corpus.sh"

# The buyer can check the download against this.
( cd dist && find "${NAME}" -type f | LC_ALL=C sort \
    | while IFS= read -r f; do sha256sum "$f"; done > "${NAME}.sha256sum" )

python - "$NAME" <<'PY'
import os, sys, zipfile

name = sys.argv[1]
out = os.path.join("dist", name + ".zip")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(os.path.join("dist", name)):
        dirs.sort(); files.sort()
        for f in files:
            full = os.path.join(root, f)
            arc = os.path.relpath(full, "dist").replace(os.sep, "/")
            # executables keep their mode; everything else is a plain file
            mode = 0o755 if os.access(full, os.X_OK) and not f.endswith((".md", ".sh")) else 0o644
            if f.endswith(".sh") or f == "preflight":
                mode = 0o755
            info = zipfile.ZipInfo(arc, date_time=(2026, 1, 1, 0, 0, 0))
            info.external_attr = (0o100000 | mode) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            with open(full, "rb") as fh:
                z.writestr(info, fh.read())
print("wrote", out, os.path.getsize(out), "bytes")
PY

rm -rf "dist/${NAME}"
# keep the payload so packagecheck can compare; drop nothing silently
ls -l dist
cat "dist/${NAME}.sha256sum"
