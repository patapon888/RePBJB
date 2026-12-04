#!/bin/sh
##Suspend integration

# On B300, netagent lives in cramfs; on B288 it's directly in /ebrmain/bin
if [ -d /config/usb_gadget ]; then
	NETAGENT=/ebrmain/cramfs/bin/netagent
else
	NETAGENT=/ebrmain/bin/netagent
fi
umount "$NETAGENT" 2>/dev/null || true
umount /var/tmp/netagent.orig 2>/dev/null || true
touch /var/tmp/netagent.orig
mount -o bind "$NETAGENT" /var/tmp/netagent.orig
mount -o bind /mnt/secure/bin/netagent "$NETAGENT"

monitor() {
while true; do
	sleep 30
	if ! [ -e /var/tmp/disconnect_pending ]; then
		continue
	fi

        # Disconnect was requested, but we're vary to do that.
        if ps | awk {'print $5'} | grep '^-sh$' > /dev/null; then
		continue
        fi
        if [ `pidof smbd | wc -w` -gt 2 ]; then
		continue
        fi
        if [ `pidof proftpd | wc -w` -gt 1 ]; then
		continue
        fi
        if [ "$(cat /sys/class/power_supply/usb/online)" -eq "1" ]; then
		continue
        fi
        if [ "$(cat /sys/class/power_supply/ac/online)" -eq "1" ]; then
		continue
	fi

	# Finally disconnect
	if ! [ -e /var/tmp/disconnect_pending ]; then
		continue
	fi
	rm -f /var/tmp/disconnect_pending
	/var/tmp/netagent.orig disconnect
done
}

monitor &

