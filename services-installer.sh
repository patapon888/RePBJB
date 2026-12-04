#!/mnt/secure/su /bin/sh
export PATH=/sbin:/usr/sbin:$PATH
PKGVER=v8

# B300 (SUN8IW15, kernel 4.9) exposes configfs at /config and runs this file
# non-interactively over the developer-mode SSH connection.
B300=0
UNINSTALL=0
for _a in "$@"; do
	[ "$_a" = "--b300" ] && B300=1
	[ "$_a" = "--uninstall" ] && UNINSTALL=1
done
[ -d /config/usb_gadget ] && B300=1

install_log=/mnt/ext1/pbjb_install_log.txt
if [ $B300 = 0 ]; then
	exec 1<&-
	exec 2<&-
	exec 1<>$install_log
	exec 2>&1
fi
set -x

if [ $B300 = 0 ]; then
	iv2sh SetActiveTask `pidof bookshelf.app` 0
fi

PVER=`cat /mnt/secure/.pkgver 2>/dev/null`

base=/mnt/ext1/system/config/settings
settings=$base/settings.json
rootset=$base/rootsettings.json
old=/ebrmain/config/settings/settings.json

remove_bind() {
	umount -l /usr/share/terminfo 2>/dev/null || true
	umount -l /ebrmain/bin/netagent 2>/dev/null || true
	umount -l /ebrmain/cramfs/bin/netagent 2>/dev/null || true
	umount -l /var/tmp/netagent.orig 2>/dev/null || true
	for n in ins_usbnet rm_usbnet ins_usb_mod rm_usb_mod usb_test; do
		umount -l /lib/modules/$n.sh 2>/dev/null || true
	done
}

bk=/var/tmp/backup_etc
backup_config() {
	rm -rf /var/tmp/backup_etc
	mkdir -p /var/tmp/backup_etc
	cp -af /mnt/secure/etc/firewall $bk 2>/dev/null || true
	cp -af /mnt/secure/etc/*passwd $bk 2>/dev/null || true
	cp -af /mnt/secure/etc/*.conf $bk 2>/dev/null || true
	cp -af /mnt/secure/etc/dropbear_ecdsa_host_key $bk 2>/dev/null || true
}
restore_config() {
	cp -af $bk/* /mnt/secure/etc/ 2>/dev/null || true
}

say() {
	# say <dialog-type> "" "<message>" [buttons...]
	if [ $B300 = 1 ]; then
		echo "INFO: $3"
		return 1
	fi
	dialog "$@"
}

root_rw() {
	mount -o remount,rw / 2>/dev/null || true
}
root_ro() {
	sync
	mount -o remount,ro / 2>/dev/null || true
}

strip_boot_hook() {
	[ -f /etc/init.d/usb ] || return 0
	if grep -qF "mnt/secure/etc/rcS" /etc/init.d/usb 2>/dev/null; then
		root_rw
		grep -v -e "mnt/secure/etc/rcS" -e "^# pbjb services" /etc/init.d/usb > /tmp/_usb.tmp 2>/dev/null
		# cat preserves the destination inode/mode; cp -f may replace it 0644,
		# which makes the vendor rcS skip the script entirely ([ -x ... ]).
		cat /tmp/_usb.tmp > /etc/init.d/usb 2>/dev/null || true
		chmod 755 /etc/init.d/usb 2>/dev/null || true
		rm -f /tmp/_usb.tmp
		root_ro
	fi
}

install_boot_hook() {
	# B300: /mnt/secure/runonce/*.sh is deleted by monitor at boot because
	# chattr is not supported on this ext2 mount. Hook /etc/init.d/usb.
	# /mnt/secure can be mounted after this script runs, so the hook waits
	# for (and tries to mount) p6 before starting rcS.
	[ -f /etc/init.d/usb ] || return 0
	strip_boot_hook
	root_rw
	cat >> /etc/init.d/usb <<'HOOK'

# pbjb services
( i=0; while [ $i -lt 90 ] && [ ! -f /mnt/secure/etc/rcS ]; do grep -q " /mnt/secure " /proc/mounts || mount /dev/mmcblk0p6 /mnt/secure 2>/dev/null; sleep 1; i=$(expr $i + 1); done; [ -f /mnt/secure/etc/rcS ] && /bin/sh /mnt/secure/etc/rcS >>/mnt/secure/hook.log 2>&1 ) &
HOOK
	chmod 755 /etc/init.d/usb 2>/dev/null || true
	root_ro
}

remove_boot_hook() {
	strip_boot_hook
}

install_su() {
	if [ $B300 = 1 ]; then
		# B300/6.10: /mnt/secure is remounted without SUID semantics and has
		# no immutable flag, so a SUID file there loses its bits. The real
		# binary lives on /bin; /mnt/secure/su is only a symlink to it.
		[ -e /mnt/secure/su ] || [ -L /mnt/secure/su ] || return 0
		root_rw
		rm -f /bin/pbjbsu
		if cp -f /mnt/secure/su /bin/pbjbsu 2>/dev/null; then
			chown 0:0 /bin/pbjbsu
			chmod 4755 /bin/pbjbsu
		fi
		rm -f /mnt/secure/su
		ln -sf /bin/pbjbsu /mnt/secure/su
		# Keep the stock busybox su at /bin/su (the monitor and some
		# firmware scripts call plain 'su'); pbjb's helper is separate.
		if [ ! -e /bin/su ] && [ ! -L /bin/su ]; then
			ln -sf /bin/busybox /bin/su
		fi
		sync
		root_ro
		if [ ! -x /bin/pbjbsu ]; then
			say 3 "" "Failed to install su on /bin" "OK"
			return 1
		fi
	else
		[ -e /mnt/secure/su ] || return 0
		chown 0:0 /mnt/secure/su
		chmod 4755 /mnt/secure/su
		chattr +i /mnt/secure/su 2>/dev/null || true
	fi
}

uninstall() {
	remove_bind
	remove_boot_hook
	chattr -i /mnt/secure/runonce/*.sh 2>/dev/null || true
	rm -rf /mnt/secure/runonce/*.sh /mnt/secure/bin /mnt/secure/etc /mnt/secure/lib /mnt/secure/.pkgver
	rm -f /mnt/secure/su
	if [ $B300 = 1 ]; then
		root_rw
		rm -f /bin/pbjbsu
		root_ro
	fi
	rm -f $settings
	mv -f $settings.old $settings 2>/dev/null || true

	if [ $B300 = 1 ]; then
		echo "Services uninstalled. Reboot the device."
	else
		dialog 2 "" "Services uninstalled, restart is needed." "Restart now" "Restart later"
		if [ $? == 1 ]; then
			sync
			reboot
		fi
	fi
	exit 0
}

if [ $UNINSTALL = 1 ]; then
	uninstall
fi

if [ "$PVER" != "" ]; then
	if [ "$PVER" != "$PKGVER" ]; then
		if [ $B300 = 1 ]; then
			echo "Updating from $PVER to $PKGVER"
		else
			dialog 1 "" "Version $PVER already installed" "Update to $PKGVER" "Cancel" "Uninstall"
			st=$?
			if [ $st == 3 ]; then
				uninstall
			elif [ $st == 2 ]; then
				exit 0
			fi
		fi
	else
		if [ $B300 = 1 ]; then
			echo "Version $PVER already installed, reinstalling"
		else
			dialog 1 "" "Version $PVER already installed." "Cancel" "Uninstall"
			if [ $? == 2 ]; then
				uninstall
			fi
			exit 0
		fi
	fi
else
	if [ $B300 = 0 ]; then
		dialog 1 "" "Do you wish to install $PKGVER?" "Yes" "No"
		if [ $? != 1 ]; then
			exit 0
		fi
	fi
fi

mkdir -p /mnt/ext1/public_html 2>/dev/null || true
echo "*.html files are served from here if 'HTTP server' option is enabled. dynamic pages can be served by *.cgi scripts." > /mnt/ext1/public_html/index.html
mkdir -p /mnt/ext1/public 2>/dev/null || true
echo 'Files in here are served to public via smb:\\pocketbook\public, ftp://anonymous@pocketbook and http://pocketbook/public/' > /mnt/ext1/public/README.txt
mkdir -p /mnt/ext1/.ssh 2>/dev/null || true
mkdir -p /mnt/ext1/system/etc/init.d 2>/dev/null || true
mkdir -p /mnt/ext1/system/config/settings 2>/dev/null || true

ARCHIVE=`awk '/^__DATA/ {print NR + 1; exit 0; }' $0`

remove_bind
backup_config

chattr -i /mnt/secure/runonce/*.sh 2>/dev/null || true
chattr -i /mnt/secure/init.d 2>/dev/null || true
chattr -i /mnt/secure/rcS 2>/dev/null || true
chattr -i /mnt/secure/etc 2>/dev/null || true
chattr -i /mnt/secure/init.d/* 2>/dev/null || true
rm -rf /mnt/secure/init.d 2>/dev/null || true
rm -f /mnt/secure/rcS 2>/dev/null || true
rm -f /mnt/secure/.pkgver
rm -f /mnt/secure/su
rm -rf /mnt/secure/etc /mnt/secure/bin /mnt/secure/lib

echo "Extracting"
chmod 755 /mnt/secure
tail -n+$ARCHIVE $0 | (cd /mnt/secure && tar xvz -C /mnt/secure)

if [ $? != 0 ]; then
	say 3 "" "Install files extraction failed." "OK"
	exit 1
fi

restore_config
install_su
echo $PKGVER > /mnt/secure/.pkgver

if [ $B300 = 1 ]; then
	# runonce is unreliable on B300; the /etc/init.d/usb hook is used instead.
	rm -f /mnt/secure/runonce/*.sh
else
	chattr +i /mnt/secure/runonce/*.sh 2>/dev/null || true
fi

if [ ! -e /mnt/secure/etc/passwd ]; then
	# Keep the existing password across uninstall/reinstall (rootpassword.txt
	# line 1 is "password=..."; later lines are the settings checksum).
	if [ -s /mnt/ext1/rootpassword.txt ]; then
		PW="$(head -1 /mnt/ext1/rootpassword.txt | cut -c 10-)"
		if [ -n "$PW" ] && [ "$PW" != "(keep unchanged)" ]; then
			echo -n "$PW" > /mnt/secure/etc/passwd
		fi
	fi
	if [ ! -e /mnt/secure/etc/passwd ]; then
		PW=$RANDOM
		echo -n password=$PW > /mnt/ext1/rootpassword.txt
		echo -n "$PW" > /mnt/secure/etc/passwd
	fi
fi

if [ $B300 = 1 ]; then
	install_boot_hook
fi

# Settings menu (both generations; B300 uses the same paths).
if [ -e $settings ] && ! grep rootsettings $settings > /dev/null; then
	old=$settings.old
	mv -f $settings $old
fi

if [ ! -e $settings ]; then
	cat <<_EOF > $settings
[

	{
		"control_type" : "submenu",
		"icon_id"      : "ci_system",
		"from_file"    : "./rootsettings.json",
		"title_id"     : "Rooted device settings",
	},
_EOF
	tail -n +2 $old >> $settings
fi

cat <<_EOF > $rootset
[
	{
		"control_type" : "executable",
		"icon_id" : "ci_softwareinfo",
		"id" : "rootapply",
		"storage" : [ "/mnt/secure/bin/sysstat.app" ],
		"title_id" : "System status"
	},
	{
		"control_type" : "executable",
		"icon_id" : "ci_swupdate",
		"id" : "rootapply",
		"storage" : [ "/mnt/secure/bin/applysettings.app" ],
		"title_id" : "Reboot to apply changes"
	},
	{
		"id"            :   "password_set",
		"title_id"      :   "Root password",
		"icon_id"       :   "ci_set_password",
		"control_type"  :   "edit",
		"kind"          :   "text",
		"default"       :   "(keep unchanged)",
		"storage"       :   ["/mnt/ext1/rootpassword.txt, password"],
	}
_EOF
for n in /mnt/secure/etc/init.d/*.sh; do
	desc="$(head -2 $n | tail -1)"
	if [ "${desc:0:2}" != "##" ]; then
		continue
	fi
	desc=${desc:2}
	n=${n##*/}
	bn=${n:3}
	id=${bn/.sh/}
	cat <<_EOF >> $rootset
	,{
		"id": "root_$id",
		"storage" : [ "\${SYSTEM_CONFIG_PATH}/rootsettings.cfg, $id" ],
		"values" : [ ":0:@Off", ":1:@On" ],
		"control_type" : "switch",
		"kind": "none",
		"default" : ":1:@On",
		"title_id" : "$desc",
	}
_EOF
done
echo "]" >> $rootset

# Original pbjb wrote this early, then rm -f'd it before extraction and never
# rewrote it. Write it again as the last step, after all removal is done.
if ! echo $PKGVER > /mnt/secure/.pkgver 2>/dev/null; then
	say 3 "" "Failed to write /mnt/secure/.pkgver" "OK"
fi
chmod 644 /mnt/secure/.pkgver 2>/dev/null || true

sync
if [ $B300 = 1 ]; then
	echo "Installation complete. Reboot the device to start services."
	echo "SSH: port 22 and 2221, root, password from /mnt/ext1/rootpassword.txt"
else
	say 1 "" "Services installed, restart is needed to get em running." "Restart now" "Restart later"
	if [ $? == 1 ]; then
		sync
		/sbin/reboot
	fi
fi
exit 0
__DATA
