#!/bin/bash
# cygwin-source.sh <Cygwin package version> <dir>: downloads the source package of
# that Cygwin release, cygwin-<version>-src.tar.xz, into <dir>, checked against the
# SHA-512 listed in the mirror's setup.ini, and prints its path. The LGPL asks
# whoever ships cygwin1.dll to provide its source: the release attaches this file
# next to the Windows package. Mirrors: CYGWIN_MIRRORS (space separated).
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 <Cygwin package version> <dir>" >&2; exit 1; }
v=$1 out=$2
mirrors=${CYGWIN_MIRRORS:-"https://mirrors.kernel.org/sourceware/cygwin https://cygwin.mirror.constant.com https://mirrors.netix.net/cygwin"}
name=cygwin-$v-src.tar.xz
# Under Cygwin, Windows' own curl.exe (found through PATH) cannot write to Cygwin paths
if [ "$(uname -o 2>/dev/null)" = Cygwin ]; then
    case $(command -v curl || true) in
        /usr/bin/curl|/bin/curl) ;;
        *) echo "Cygwin's curl package is needed (found: $(command -v curl || echo none))" >&2; exit 1;;
    esac
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for m in $mirrors; do
    m=${m%/}
    curl -fsSL --retry 2 --connect-timeout 20 -o "$tmp/setup.ini" "$m/x86_64/setup.ini" || { echo "no setup.ini from $m" >&2; continue; }
    # source: <path> <size> <sha512>, for the exact file name
    read -r path size sha < <(awk -v n="$name" '$1 == "source:" { k = split($2, p, "/"); if (p[k] == n) { print $2, $3, $4; exit } }' "$tmp/setup.ini") || true
    [ -n "${sha:-}" ] || { echo "$name not listed by $m" >&2; continue; }
    curl -fsSL --retry 2 --connect-timeout 20 -o "$tmp/$name" "$m/$path" || { echo "cannot download $m/$path" >&2; continue; }
    got=$(wc -c < "$tmp/$name" | tr -d ' ')
    [ "$got" = "$size" ] || { echo "$name from $m: $got bytes, setup.ini says $size" >&2; continue; }
    echo "$sha  $tmp/$name" | sha512sum -c --quiet - || { echo "$name from $m: SHA-512 mismatch" >&2; continue; }
    mkdir -p "$out"
    mv "$tmp/$name" "$out/$name"
    echo "$out/$name"
    exit 0
done
echo "cannot get $name from any mirror" >&2
exit 1
