#!/bin/sh
if [ -d /config/usb_gadget ]; then
	# B300 configfs
	GDIR=/config/usb_gadget/g1
	echo "/dev/user_int" > ${GDIR}/functions/mass_storage.0/lun.0/file
else
	# B288 android_usb
	DIR=/sys/class/android_usb/android0
	echo "/dev/user_int" > ${DIR}/f_mass_storage/lun/file
	echo "/dev/user_ext" > ${DIR}/f_mass_storage/lun1/file
fi
