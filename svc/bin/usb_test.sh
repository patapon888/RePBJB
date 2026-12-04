#!/bin/sh
if [ "$1" = "query" ]; then
	if [ -d /config/usb_gadget ]; then
		# B300 configfs
		GDIR=/config/usb_gadget/g1
		UDC=$(cat ${GDIR}/UDC 2>/dev/null | tr -d " \n")
		[ -z "$UDC" ] && exit 0
		STATE=$(cat /sys/class/udc/${UDC}/state 2>/dev/null | tr -d " \n")
		[ "$STATE" = "configured" ] && exit 99
	else
		# B288 android_usb
		USB_STATE=$(cat /sys/class/android_usb/f_mass_storage/device/state 2>/dev/null | tr -d " \n")
		[ "$USB_STATE" = "CONFIGURED" ] && exit 99
	fi
fi
exit 0
