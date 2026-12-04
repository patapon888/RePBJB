#!/bin/sh
PKGVER=v8

# B300 (SUN8IW15, kernel 4.9) exposes configfs at /config and uses iv2sh
# WriteConfig instead of Dirty COW (CVE-2025-1424).
B300=0
[ -d /config/usb_gadget ] && B300=1

iv2sh SetActiveTask `pidof bookshelf.app` 0

# --- already rooted? -------------------------------------------------------
SU=""
[ -x /mnt/secure/su ] && SU=/mnt/secure/su
[ -z "$SU" ] && [ -x /bin/pbjbsu ] && SU=/bin/pbjbsu

if [ -n "$SU" ]; then
	dialog 2 "" "Do you wish to remove root and services?" "Yes" "No"
	if [ $? != 1 ]; then
		exit 0
	fi
	# Run the removal through the SUID helper; this script runs as reader.
	$SU /bin/sh -c '
		for n in ins_usbnet rm_usbnet ins_usb_mod rm_usb_mod usb_test; do
			umount -l /lib/modules/$n.sh 2>/dev/null
		done
		umount -l /usr/share/terminfo 2>/dev/null
		umount -l /ebrmain/cramfs/bin/netagent 2>/dev/null
		umount -l /ebrmain/bin/netagent 2>/dev/null
		umount -l /var/tmp/netagent.orig 2>/dev/null
		if [ -f /etc/init.d/usb ]; then
			mount -o remount,rw / 2>/dev/null
			grep -v "mnt/secure/etc/rcS" /etc/init.d/usb > /tmp/_usb.tmp 2>/dev/null
			cp -f /tmp/_usb.tmp /etc/init.d/usb 2>/dev/null
			rm -f /tmp/_usb.tmp
			sync
		fi
		rm -f /mnt/secure/developer_mode /mnt/secure/developer_mode.back
		rm -f /mnt/secure/su /bin/pbjbsu
		rm -rf /mnt/secure/runonce /mnt/secure/bin /mnt/secure/etc /mnt/secure/lib
		rm -f /mnt/secure/.pkgver
		sync
	'
	if [ -e /mnt/secure/su ] || [ -e /bin/pbjbsu ]; then
		dialog 3 "" "Failed to remove root" "OK"
	else
		dialog 1 "" "Root and services removed." "Restart now" "Restart later"
		if [ $? == 1 ]; then
			sync
			iv2sh reboot
		fi
	fi
	exit 0
fi

# --- B300: enable developer mode, then install over USB SSH ----------------
if [ $B300 = 1 ]; then
	dialog 2 "" "Install root? (B300)

Phase 1 of 2: enable developer mode.
The device will reboot. Then connect it by USB, set
your PC to 192.168.205.2/24 and copy Services.app to
the device:

  cat Services.app | ssh root@192.168.205.1 \\
    'cat > /tmp/pbjb.app && sh /tmp/pbjb.app --b300'

(or run ./install-b300.sh on the PC)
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

Restart now, then install Services.app from your PC." "Restart now" "Restart later"
	if [ $? == 1 ]; then
		sync
		iv2sh reboot
	fi
	exit 0
fi

# --- B288 (SUN8IW10, kernel 3.x): Dirty COW --------------------------------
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
