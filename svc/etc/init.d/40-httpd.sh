#!/bin/sh
##HTTP & WebDAV server
mkdir /mnt/ext1/public_html 2>/dev/null || true
if [ "$1" != "" ]; then
        ln -s $0 /tmp/service.$1 2>/dev/null || true
fi
lighttpd -f /mnt/secure/etc/lighttpd.conf 2>/dev/null || true
