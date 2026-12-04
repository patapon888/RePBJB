#!/bin/sh
if [ -d /config/usb_gadget ]; then
	# B300 configfs
	GDIR=/config/usb_gadget/g1
	echo > ${GDIR}/functions/mass_storage.0/lun.0/file
else
	# B288 android_usb
	DIR=/sys/class/android_usb/android0
	echo > ${DIR}/f_mass_storage/lun/file
	echo > ${DIR}/f_mass_storage/lun1/file
	echo > ${DIR}/f_mass_storage/lun2/file
fi

# Resume services that request it
export PATH=/mnt/secure/bin:/sbin:/usr/sbin:$PATH
for f in /tmp/resume.*; do
	if [ -O "$f" ]; then
		"$f"
	fi
done
