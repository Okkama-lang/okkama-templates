#!/usr/bin/env bash
# A clean Blade consumer: sync, check, build, compare every example, then test
# the installed copy. Needs Okkama 0.14.0 or a 0.13 nightly, blade, git and rsync.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
test_dir="${OKKAMA_TEMPLATES_TEST_DIR:-$here/.test}"
mkdir -p "$test_dir"
test_dir="$(cd "$test_dir" && pwd)"
work="$test_dir/blade"
rm -rf "$work"
mkdir -p "$work/templates" "$work/app/src"
(cd "$here" && git ls-files -co --exclude-standard | grep -v '^\.test/' | rsync -a --files-from=- ./ "$work/templates/")
cd "$work/app"
cat > blade.toml <<TOML
[module]
name = "template_examples"
version = "1.0.0"

[apps.orders]
entry = "src/orders.ok"
output = "target/orders.spb"

[apps.page]
entry = "src/page.ok"
output = "target/page.spb"

[dependencies]
templates = { path = "../templates", version = "0.2.0" }
TOML
cp "$here"/examples/*.ok src/
blade sync
for name in orders page; do
    okkama check "src/$name.ok"
    okkama lint "src/$name.ok"
    if [[ "${OKKAMA_TEMPLATES_CHECK_ONLY:-}" != 1 ]]; then
        blade build "$name"
        blade run "$name" > "$work/$name.out"
        diff -u "$here/examples/$name.out" "$work/$name.out"
    fi
done
if [[ "${OKKAMA_TEMPLATES_CHECK_ONLY:-}" == 1 ]]; then exit 0; fi
for f in pkg/templates/src/*.ok; do
    if grep -Eq '^(async )?test "' "$f"; then
        echo "== $f"
        okkama run -t "$f"
    fi
done
