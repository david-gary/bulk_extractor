#!/bin/bash
# scripts/assemble_github_release.py and scripts/release.sh must write the same bulk_extractor64-licenses.txt here too.
set -euo pipefail
out=$(mktemp -d)
git archive --format=tar.gz --prefix=bulk_extractor-0/ -o "$out/source.tar.gz" HEAD
python3 - "$out" <<'PY'
import pathlib
import sys

sys.path.insert(0, "scripts")
import assemble_github_release as release

out = pathlib.Path(sys.argv[1])
(out / "from_python.txt").write_bytes(release.license_notices(out / "source.tar.gz"))
PY
command=$(sed -n 's/^(cd "\$release_src" && \(tail .*\)) \\$/\1/p' scripts/release.sh)
test -n "$command"
echo "release.sh runs: $command"
bash -c "$command" > "$out/from_shell.txt"
tail --version | head -1
wc -c "$out/from_python.txt" "$out/from_shell.txt"
cmp "$out/from_python.txt" "$out/from_shell.txt"
grep -c '^==> ' "$out/from_shell.txt"
