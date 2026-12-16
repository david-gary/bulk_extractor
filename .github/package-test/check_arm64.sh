#!/bin/bash
# The decmpfs and lzfse tests with ASan and UBSan, on a platform where the decoder uses its 32-bit bit reader:
# with the decoder as it is, which must give no report, and with its unaligned load put back, which must give one.
set -euo pipefail
cd src
echo | gcc -dM -E - | grep -E '__(aarch64|arm64|x86_64)__' || true
run() {
    srcdir=$PWD ./test_be '*lzfse*,*decmpfs*' > "$1" 2>&1 || { tail -50 "$1"; exit 1; }
    tail -3 "$1"
    echo "UBSan reports in the decoder:"
    grep -oE 'third_party/lzfse/[a-z_]+\.[ch]:[0-9]+:[0-9]+: runtime error: .*' "$1" | sed 's/0x[0-9a-f]*/ADDRESS/g' | sort | uniq -c || echo "  none"
}
run as_it_is.log
if grep -q 'third_party/lzfse.*runtime error' as_it_is.log; then exit 1; fi
python3 - <<'PY'
import pathlib
path = pathlib.Path("third_party/lzfse/lzfse_fse.h")
text = path.read_text()
fixed = "    uint32_t incoming;\n    memcpy(&incoming, buf, 4);\n"
assert text.count(fixed) == 1
path.write_text(text.replace(fixed, "    uint32_t incoming = *((uint32_t *)buf);\n"))
PY
make -j4 test_be > rebuild.log 2>&1 || { tail -30 rebuild.log; exit 1; }
run before_the_fix.log
grep -q 'lzfse_fse.h.*misaligned' before_the_fix.log
