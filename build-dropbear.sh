#!/bin/sh
# Build dropbear 2024.85 with the pbjb master-password (-Y) and forced-home (-H)
# patches, statically, for B300/B288.
#
# Needs an ARM musl toolchain in $PATH (or set HOST/CC/STRIP), e.g. the
# arm-buildroot-linux-musleabihf one from the README.
set -e

VER=2024.85
HOST=${HOST:-arm-buildroot-linux-musleabihf}
CC=${CC:-${HOST}-gcc}
STRIP=${STRIP:-${HOST}-strip}
URL=${URL:-https://matt.ucc.asn.au/dropbear/releases/dropbear-$VER.tar.bz2}
TOP=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BUILD=$TOP/build
SRC=$BUILD/dropbear-$VER

mkdir -p "$BUILD"
if [ ! -f "$BUILD/dropbear-$VER.tar.bz2" ]; then
	echo "Downloading dropbear $VER ..."
	curl -fsSL -o "$BUILD/dropbear-$VER.tar.bz2" "$URL"
fi
if [ ! -d "$SRC" ]; then
	tar xjf "$BUILD/dropbear-$VER.tar.bz2" -C "$BUILD"
fi

cd "$SRC"
if [ ! -f .pbjb-patched ]; then
	patch -p1 < "$TOP/patches/dropbear-$VER-pbjb.patch"
	touch .pbjb-patched
fi

CC="$CC" ./configure \
	--host="$HOST" \
	--disable-harden \
	--disable-zlib --disable-syslog --disable-shadow \
	--disable-lastlog --disable-utmp --disable-utmpx \
	--disable-wtmp --disable-wtmpx --disable-loginfunc \
	--disable-pututline --disable-pututxline --disable-pam \
	CFLAGS="-DPUBKEY_RELAXED_PERMS=1 -D__mempcpy=mempcpy -ffunction-sections -fdata-sections -fno-pie" \
	LDFLAGS="-static -Wl,-gc-sections -no-pie" \
	--prefix=/mnt/secure

make PROGRAMS="dropbear dbclient scp" MULTI=1 STATIC=1 -j"$(nproc)"
"$STRIP" dropbearmulti -o "$TOP/svc/bin/dropbear"
chmod 755 "$TOP/svc/bin/dropbear"
echo "Built: $(file "$TOP/svc/bin/dropbear")"
