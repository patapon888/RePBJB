#!/bin/sh
umount /etc/localtime 2>/dev/null || true
cp -Lf /etc/localtime /var/tmp/localtime 2>/dev/null || true
cp -af /mnt/secure/etc/terminfo /var/tmp/terminfo
mount -o bind /var/tmp/localtime /etc/localtime
mount -o bind /var/tmp/terminfo /usr/share/terminfo

