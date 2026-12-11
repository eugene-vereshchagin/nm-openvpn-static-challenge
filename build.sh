#!/bin/sh
# Rebuild the patched Debian 13 (trixie) packages from the official Debian sources.
#
#   ./build.sh                 # both packages
#   ./build.sh nm-openvpn      # only network-manager-openvpn
#   ./build.sh plasma-nm       # only plasma-nm
#
# Needs: dpkg-dev, curl and the build dependencies of each package
# (the script prints the apt command if they are missing).
# Result: .deb files in ./out
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
WORK="$HERE/work"
OUT="$HERE/out"
POOL=https://deb.debian.org/debian/pool/main

fetch() { # dir dsc files...
	dir=$1; shift
	for f in "$@"; do
		[ -f "$WORK/$f" ] || curl -fsSL -o "$WORK/$f" "$POOL/$dir/$f"
	done
}

build() { # src debver newver patchdir patchname dist message files...
	src=$1 debver=$2 newver=$3 pdir=$4 pname=$5 dist=$6 msg=$7; shift 7
	upver=${debver%-*}
	tree="$WORK/$src-$upver"
	rm -rf "$tree"
	(cd "$WORK" && dpkg-source -x "${src}_${debver}.dsc" "$tree")

	mkdir -p "$tree/debian/patches"
	cp "$HERE/patches/$pdir/$pname" "$tree/debian/patches/$pname"
	echo "$pname" >> "$tree/debian/patches/series"

	{
		printf '%s (%s) %s; urgency=medium\n\n' "$src" "$newver" "$dist"
		printf '  * %s\n\n' "$msg"
		printf ' -- Local Build <root@localhost>  %s\n\n' "$(date -R)"
		cat "$tree/debian/changelog"
	} > "$tree/debian/changelog.new"
	mv "$tree/debian/changelog.new" "$tree/debian/changelog"

	if ! (cd "$tree" && dpkg-checkbuilddeps); then
		echo "Install the build dependencies first:" >&2
		echo "  sudo apt build-dep $tree" >&2
		exit 1
	fi
	(cd "$tree" && dpkg-buildpackage -b -us -uc)
	mkdir -p "$OUT"
	mv "$WORK"/*"${newver#*:}"*.deb "$OUT"/
}

mkdir -p "$WORK"
what=${1:-all}

if [ "$what" = all ] || [ "$what" = nm-openvpn ]; then
	fetch n/network-manager-openvpn \
		network-manager-openvpn_1.12.3-1~deb13u1.dsc \
		network-manager-openvpn_1.12.3-1~deb13u1.debian.tar.xz \
		network-manager-openvpn_1.12.3.orig.tar.xz
	build network-manager-openvpn 1.12.3-1~deb13u1 1.12.3-1~deb13u1+sc1 \
		network-manager-openvpn static-challenge.patch trixie \
		"Local build: support OpenVPN static-challenge (TOTP codes)."
fi

if [ "$what" = all ] || [ "$what" = plasma-nm ]; then
	fetch p/plasma-nm \
		plasma-nm_6.3.4-2.dsc \
		plasma-nm_6.3.4-2.debian.tar.xz \
		plasma-nm_6.3.4.orig.tar.xz \
		plasma-nm_6.3.4.orig.tar.xz.asc
	build plasma-nm 6.3.4-2 4:6.3.4-2+sc1 \
		plasma-nm openvpn-static-challenge.patch unstable \
		"Local build: OpenVPN advanced dialog keeps static-challenge; export writes it."
fi

echo
echo "Done:"
ls -1 "$OUT"
