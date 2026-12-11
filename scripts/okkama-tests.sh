#!/usr/bin/env bash
# Builds a clean Blade project that depends on a copy of this repository (as
# pkg/templates) with examples/orders.ok as its program, runs it with
# `blade run` and compares the output with examples/orders.out, then runs the
# package's unit tests from the installed copy. Needs `okkama` and `blade`
# (0.7.5) on PATH. OKKAMA_TEMPLATES_CHECK_ONLY=1 stops after `blade sync` and
# type-checks and lints the program.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
work="${OKKAMA_TEMPLATES_TEST_DIR:-$here/.test}/blade"
rm -rf "$work"
mkdir -p "$work/templates" "$work/app/src"
(cd "$here" && git ls-files -co --exclude-standard | grep -v '^\.test/' | rsync -a --files-from=- ./ "$work/templates/")
cd "$work/app"
cat > blade.toml <<TOML
[module]
name = "orders"
version = "1.0.0"

[build]
entry = "src/main.ok"
output = "target/orders.spb"

[dependencies]
templates = { path = "../templates", version = "0.1.0" }
TOML
cp "$here/examples/orders.ok" src/main.ok
blade sync
if [[ "${OKKAMA_TEMPLATES_CHECK_ONLY:-}" == 1 ]]; then
    okkama check src/main.ok
    okkama lint src/main.ok
    exit 0
fi
blade build
blade run > "$work/orders.out"
diff -u "$here/examples/orders.out" "$work/orders.out"
for f in pkg/templates/src/*.ok; do
    if grep -q '^test "' "$f"; then
        echo "== $f"
        okkama run -t "$f"
    fi
done
