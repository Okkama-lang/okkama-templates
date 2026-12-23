#!/usr/bin/env bash
# Installs a released or nightly Okkama toolchain (okkama, blade, sparrow) into PREFIX
# after checking the archive against the release's .sha256 file.
#     scripts/install-okkama.sh 0.14.0 linux-x86_64 "$HOME/okkama-0.14.0"
set -euo pipefail
version="${1:?version or nightly, e.g. 0.14.0}"
platform="${2:?platform: linux-x86_64 or macos-aarch64}"
prefix="${3:?install prefix}"
# The upstream installer embeds this path in its generated uninstall script.
if [[ ! "$prefix" =~ ^[a-zA-Z0-9/._+~-]+$ ]]; then
    echo 'unsafe install prefix: use only ASCII letters, digits and /._+~-' >&2
    exit 1
fi
if [[ "$prefix" != /* ]]; then
    echo 'install prefix must be an absolute path' >&2
    exit 1
fi
if [[ ! "$platform" =~ ^(linux-x86_64|linux-aarch64|macos-x86_64|macos-aarch64)$ ]]; then
    echo 'unsupported platform' >&2; exit 1
fi
if [[ "$version" != nightly && ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo 'expected nightly or a numeric major.minor.patch version' >&2; exit 1
fi
download() {
    if ! curl -fsSL "$@"; then
        echo "failed to download ${!#}" >&2
        exit 1
    fi
}
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
if [[ "$version" == nightly ]]; then
    # Select by validated date, independently of API ordering.
    download 'https://api.github.com/repos/Okkama-lang/okkama/releases?per_page=100' > "$work/releases.json"
    url="$(python3 - "$work/releases.json" "$platform" <<'PYTHON'
import datetime, json, re, sys
releases = json.load(open(sys.argv[1]))
def dated(r):
    tag = r.get('tag_name', '')
    if not re.fullmatch(r'okkama-nightly-\d{4}-\d{2}-\d{2}', tag):
        return False
    try:
        datetime.date.fromisoformat(tag[len('okkama-nightly-'):])
    except ValueError:
        return False
    return r.get('prerelease') is True and r.get('draft') is False
nightlies = [r for r in releases if dated(r)]
if not nightlies:
    raise SystemExit('no Okkama nightly release found')
release = max(nightlies, key=lambda r: r['tag_name'])
pattern = r'okkama-[0-9]+\.[0-9]+\.[0-9]+-dev-nightly\.[0-9]{8}\.[a-f0-9]+-' + re.escape(sys.argv[2]) + r'\.tar\.gz'
assets = [a for a in release.get('assets', []) if re.fullmatch(pattern, a.get('name', ''))]
if len(assets) != 1:
    raise SystemExit('expected one nightly archive for ' + sys.argv[2])
archive = assets[0]
checksums = [a for a in release['assets'] if a.get('name') == archive['name'] + '.sha256']
if len(checksums) != 1:
    raise SystemExit('expected one nightly checksum; missing or ambiguous')
base = 'https://github.com/Okkama-lang/okkama/releases/download/' + release['tag_name'] + '/'
for asset in [archive, checksums[0]]:
    if asset.get('browser_download_url') != base + asset['name']:
        raise SystemExit('invalid release download URL for ' + asset['name'])
print(base + archive['name'])
PYTHON
)"
    name="${url##*/}"
    base="${url%/*}"
else
    name="okkama-$version-$platform.tar.gz"
    base="https://github.com/Okkama-lang/okkama/releases/download/v$version"
fi
download -o "$work/$name" "$base/$name"
download -o "$work/$name.sha256" "$base/$name.sha256"
expected="$(awk '{print $1}' "$work/$name.sha256")"
if command -v sha256sum >/dev/null; then actual="$(sha256sum "$work/$name" | awk '{print $1}')"
else actual="$(shasum -a 256 "$work/$name" | awk '{print $1}')"; fi
if [[ "$expected" != "$actual" ]]; then
    echo "checksum mismatch for $name: expected $expected, got $actual" >&2
    exit 1
fi
mkdir -p "$work/x"
tar -xzf "$work/$name" -C "$work/x"
"$work/x/${name%.tar.gz}/install.sh" --prefix "$prefix"
"$prefix/bin/okkama" --version
