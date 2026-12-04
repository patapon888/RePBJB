#!/mnt/secure/su /bin/sh
iv2sh SetActiveTask `pidof settings.app` 0
ip=$(ifconfig 2>/dev/null | grep 'inet addr' | grep -v '127\.0\.0\.1' | sed -e 's/.*addr:\([^ ]*\).*/\1/g' | head -1)
if [ "$ip" = "" ]; then
        ip="not connected"
fi
svcs=""
check() {
if [ "$(pidof $1)" != "" ]; then
        svcs="$svcs $2"
fi
}
check dropbear SSHD
check lighttpd HTTPD
check smbd SMBD
check proftpd FTPD
dialog 1 "" "Version: $(cat /mnt/secure/.pkgver)
IP: $ip
UP: $svcs
Load:  $(cut -d ' ' -f 1-3 < /proc/loadavg)
$(cat /proc/meminfo | grep -E "^Mem|^Cached" | sed -e 's/: */: /g')" "OK"
