#!/bin/bash
# third-party-notices.sh <version> <linux|macos|windows> <OpenSSL include dir>
# Writes on stdout the THIRD_PARTY_NOTICES.txt of a package: the libraries linked
# into iperf3v or shipped next to it, their versions, their licenses (full texts)
# and, where the license asks for it, where to get their source. iperf3 itself
# and the code it includes are covered by LICENSE. Run by package-*.sh; linux
# inside Alpine (musl version from apk), windows under Cygwin (versions from
# cygcheck, Cygwin's own license files from /usr/share/doc/Cygwin).
set -euo pipefail
fail() { echo "third-party-notices: $*" >&2; exit 1; }
[ $# -eq 3 ] || fail "usage: $0 <version> <linux|macos|windows> <OpenSSL include dir>"
v=$1 platform=$2 inc=$3
lic=$(cd "$(dirname "$0")" && pwd)/licenses
release=https://github.com/lbsou/iperf3v/releases/tag/v$v

ossl=$(sed -n 's/^# *define OPENSSL_VERSION_STR "\([^"]*\)".*/\1/p' "$inc/openssl/opensslv.h" 2>/dev/null || true)
[ -n "$ossl" ] || fail "OpenSSL version not found in $inc/openssl/opensslv.h"
cygver() { (cygcheck -c -d "$1" 2>/dev/null || true) | awk -v p="$1" '$1 == p {print $2}'; }

# Versions first: nothing is written when one is missing
case $platform in
linux)
    musl=$( (apk info -v 2>/dev/null || true) | sed -n 's/^musl-\([0-9][^-]*\)-r[0-9]*$/\1/p')
    [ -n "$musl" ] || fail "musl version not found (run inside Alpine)" ;;
windows)
    cyg=$(cygver cygwin) zlib=$(cygver zlib0)
    [ -n "$cyg" ] && [ -n "$zlib" ] || fail "Cygwin or zlib0 package version not found (run under Cygwin)" ;;
macos) ;;
*) fail "unknown platform $platform" ;;
esac

# Full text of a license, under a title
text() {
    [ -s "$2" ] || fail "$2 missing"
    printf '\n\n%s\n%s\n\n' "$1" "$(printf '%*s' "${#1}" '' | tr ' ' '=')"
    tr -d '\r' < "$2"
}

cat <<HEAD
iperf3v $v ($platform) - third-party software
$(printf '%*s' 60 '' | tr ' ' '=')

iperf3v (ESnet iperf3 and the code it includes) is under the license in LICENSE.
This file covers the libraries linked into the iperf3v binary or shipped next to
it, as packaged by the system used for the build (Alpine, Homebrew or Cygwin
packages, which may carry the distribution's own patches); iperf3v changes none
of them. Source links point to the upstream release. Their license texts follow
the list.

HEAD

case $platform in
linux)
    cat <<LIST
- musl libc $musl, statically linked. License: MIT (musl COPYRIGHT below).
  Source: https://musl.libc.org/releases/musl-$musl.tar.gz
- OpenSSL $ossl (libcrypto, libssl), statically linked. License: Apache-2.0.
  Source: https://github.com/openssl/openssl/releases/tag/openssl-$ossl
LIST
    text "OpenSSL - Apache License 2.0" "$lic/OpenSSL-LICENSE.txt"
    text "musl libc - COPYRIGHT" "$lic/musl-COPYRIGHT"
    ;;
macos)
    cat <<LIST
- OpenSSL $ossl (libcrypto, libssl), statically linked. License: Apache-2.0.
  Source: https://github.com/openssl/openssl/releases/tag/openssl-$ossl
LIST
    text "OpenSSL - Apache License 2.0" "$lic/OpenSSL-LICENSE.txt"
    ;;
windows)
    doc=/usr/share/doc/Cygwin
    cat <<LIST
- cygwin1.dll, the Cygwin DLL, from the Cygwin package $cyg. License: GNU LGPL
  version 3 or later, with parts under BSD-like licenses stated in their source
  files (Cygwin's license statement, the LGPL and the GPL it builds on, below).
  Source: the complete source code of this DLL, cygwin-$cyg-src.tar.xz, is
  attached to the iperf3v release this package comes from:
  $release
  (also on any Cygwin mirror, see https://cygwin.com). You may replace
  cygwin1.dll with another build of the Cygwin DLL compatible with it.
- cygcrypto-3.dll, OpenSSL $ossl (libcrypto), Cygwin build. License: Apache-2.0.
  Source: https://github.com/openssl/openssl/releases/tag/openssl-$ossl
- cygz.dll, zlib, from the Cygwin package zlib0 $zlib. License: zlib License.
  Source: https://zlib.net
LIST
    text "Cygwin - license statement (CYGWIN_LICENSE)" "$doc/CYGWIN_LICENSE"
    text "Cygwin - GNU Lesser General Public License v3" "$lic/LGPL-3.0.txt"
    text "Cygwin - GNU General Public License v3 (COPYING)" "$doc/COPYING"
    text "OpenSSL - Apache License 2.0" "$lic/OpenSSL-LICENSE.txt"
    text "zlib - License" "$lic/zlib-LICENSE"
    ;;
esac
