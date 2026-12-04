#!/bin/sh
##SSH server
# dropbear needs a real PTY for interactive sessions
mkdir -p /dev/pts
grep -q " /dev/pts " /proc/mounts 2>/dev/null || mount -t devpts devpts /dev/pts -o mode=0622 2>/dev/null
PORTS=""
if [ -d /config/usb_gadget ]; then
	# B300: the stock developer-mode dropbear owns port 22 on usb0 and allows
	# "none" authentication. Replace it with pbjb's dropbear on 22/2221.
	# Leave KOReader's own dropbear (port 2222) alone as a fallback.
	pkill -f '^/sbin/dropbear' 2>/dev/null
	pkill -f '^/mnt/secure/bin/dropbear -p 22' 2>/dev/null
	sleep 1
	PORTS="-p 22 -p 2221"
fi

# ECDSA host key so modern clients negotiate without legacy ssh-rsa flags.
KEY=/mnt/secure/etc/dropbear_ecdsa_host_key
if [ ! -f "$KEY" ] && [ -x /mnt/secure/bin/dropbearkey ]; then
	/mnt/secure/bin/dropbearkey -t ecdsa -s 256 -f "$KEY" >/dev/null 2>&1
	chmod 600 "$KEY" 2>/dev/null
fi
HOSTKEYS=""
[ -f "$KEY" ] && HOSTKEYS="$HOSTKEYS -r $KEY"
[ -f /etc/dropbear/dropbear_rsa_host_key ] && HOSTKEYS="$HOSTKEYS -r /etc/dropbear/dropbear_rsa_host_key"

i=0
while [ $i -lt 10 ]; do
	if /mnt/secure/bin/dropbear $PORTS $HOSTKEYS -m -b /mnt/secure/etc/motd -B -Y "$(cat /mnt/secure/etc/passwd)" -H /mnt/secure; then
		exit 0
	fi
	i=$(expr $i + 1)
	sleep 1
done

# Emergency fallback: the stock dropbear, so SSH is never lost.
if [ -n "$PORTS" ] && [ -x /sbin/dropbear ]; then
	/sbin/dropbear -p 22 -p 2221 -m -b /mnt/secure/etc/motd -R
fi
exit 1
