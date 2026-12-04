#!/bin/sh
PKGVER=v9

# B300 (SUN8IW15, kernel 4.9) exposes configfs at /config and uses iv2sh
# WriteConfig instead of Dirty COW (CVE-2025-1424).
B300=0
[ -d /config/usb_gadget ] && B300=1

ROOT_INSTALL=0
UNINSTALL=0
for _a in "$@"; do
	[ "$_a" = "--install-root" ] && ROOT_INSTALL=1
	[ "$_a" = "--uninstall" ] && UNINSTALL=1
done

# ---------------------------------------------------------------------------
# B300 phase 2: run as root over the developer-mode SSH.
# This script only installs the root helper; Services.app installs daemons.
# ---------------------------------------------------------------------------
if [ $B300 = 1 ] && { [ "$(id -u)" = 0 ] || [ $ROOT_INSTALL = 1 ]; }; then
	if [ "$(id -u)" != 0 ]; then
		echo "Must run as root (pipe over the developer-mode SSH)." >&2
		exit 1
	fi
	if [ $UNINSTALL = 1 ]; then
		mount -o remount,rw / 2>/dev/null
		rm -f /bin/pbjbsu /mnt/secure/su
		rm -f /mnt/secure/developer_mode /mnt/secure/developer_mode.back
		sync
		mount -o remount,ro / 2>/dev/null
		echo "Root removed: /bin/pbjbsu, /mnt/secure/su, developer_mode."
		exit 0
	fi

	# The SUID helper ships in the appended tar. Install it on /bin only:
	# /mnt/secure has no immutable flag and SUID bits there do not survive.
	ARCHIVE=`awk '/^__DATA/ {print NR + 1; exit 0; }' $0`
	TMP=/var/tmp/pbjb-jailbreak
	rm -rf $TMP
	mkdir -p $TMP
	if ! tail -n+$ARCHIVE $0 | tar xz -C $TMP su; then
		echo "Failed to extract su from Jailbreak.app" >&2
		exit 1
	fi
	mount -o remount,rw / 2>/dev/null
	if ! cp -f $TMP/su /bin/pbjbsu; then
		echo "Failed to write /bin/pbjbsu (is / read-only?)" >&2
		exit 1
	fi
	chown 0:0 /bin/pbjbsu
	chmod 4755 /bin/pbjbsu
	rm -f /mnt/secure/su
	ln -sf /bin/pbjbsu /mnt/secure/su
	chmod 755 /mnt/secure
	sync
	mount -o remount,ro / 2>/dev/null
	rm -rf $TMP
	echo "Root installed: /bin/pbjbsu (SUID), /mnt/secure/su -> /bin/pbjbsu"
	exit 0
fi

iv2sh SetActiveTask `pidof bookshelf.app` 0

# ---------------------------------------------------------------------------
# Already rooted (run from the library as reader).
# ---------------------------------------------------------------------------
SU=""
[ -x /mnt/secure/su ] && SU=/mnt/secure/su
[ -z "$SU" ] && [ -x /bin/pbjbsu ] && SU=/bin/pbjbsu

if [ -n "$SU" ]; then
	dialog 2 "" "Remove root (su) from this device?

Installed services are not removed. Uninstall Services first
if you want a clean removal." "Yes" "No"
	if [ $? != 1 ]; then
		exit 0
	fi
	$SU /bin/sh -c '
		mount -o remount,rw / 2>/dev/null
		rm -f /bin/pbjbsu /mnt/secure/su
		rm -f /mnt/secure/developer_mode /mnt/secure/developer_mode.back
		sync
		mount -o remount,ro / 2>/dev/null
	'
	if [ -e /mnt/secure/su ] || [ -e /bin/pbjbsu ]; then
		dialog 3 "" "Failed to remove root" "OK"
	else
		dialog 1 "" "Root removed." "Restart now" "Restart later"
		if [ $? == 1 ]; then
			sync
			iv2sh reboot
		fi
	fi
	exit 0
fi

# ---------------------------------------------------------------------------
# B300 phase 1: enable developer mode (CVE-2025-1424), then reboot.
# ---------------------------------------------------------------------------
if [ $B300 = 1 ]; then
	dialog 2 "" "Install root? (B300)

Phase 1 of 2: enable developer mode.
The device will reboot. Then connect it by USB, set
your PC to 192.168.205.2/24 and run:

  ./install-b300.sh

It runs Jailbreak.app (installs su) and then Services.app.
" "Yes" "No"
	if [ $? != 1 ]; then
		exit 0
	fi

	/usr/cramfs/bin/iv2sh WriteConfig /mnt/secure/developer_mode privesc 1

	if [ ! -e /mnt/secure/developer_mode ]; then
		dialog 3 "" "Could not enable developer mode.

This device may already be hardened, or /mnt/secure is
not writable by this application." "OK"
		exit 0
	fi

	dialog 1 "" "Developer mode enabled.

Restart now, then run install-b300.sh from your PC." "Restart now" "Restart later"
	if [ $? == 1 ]; then
		sync
		iv2sh reboot
	fi
	exit 0
fi

# ---------------------------------------------------------------------------
# B288 (SUN8IW10, kernel 3.x): Dirty COW installs the SUID su.
# ---------------------------------------------------------------------------
dialog 2 "" "Do you wish to install root?

* This may void warranty.
* The device will reboot on success.
* Failure can be silent.
" "Yes" "No"
if [ $? != 1 ]; then
	exit 0
fi

rm -f /var/tmp/su
rm -f /var/tmp/jailbreak
ARCHIVE=`awk '/^__DATA/ {print NR + 1; exit 0; }' $0`
tail -n+$ARCHIVE $0 | tar xz -C /var/tmp
/tmp/jailbreak "/bin/chmod 755 /mnt/secure;cp -f /tmp/su /mnt/secure/su;/bin/chown 0:0 /mnt/secure/su;/bin/chmod 4755 /mnt/secure/su;/bin/chattr +i /mnt/secure/su;/bin/sync;/sbin/reboot"
if ! [ -e /mnt/secure/su ]; then
	dialog 3 "" "Failed to install root" "OK"
fi

exit 0
__DATA
