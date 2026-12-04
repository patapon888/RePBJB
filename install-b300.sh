#!/bin/sh
# Install pbjb services on a B300 PocketBook (Era Color, InkPad Color 3, ...)
# after Jailbreak.app has enabled developer mode and the device rebooted.
#
#   ./install-b300.sh                 # USB: root@192.168.205.1
#   ./install-b300.sh root@10.0.0.42  # or an existing network address
#
# On USB, configure the PC side first:
#   Linux:  sudo ip addr add 192.168.205.2/24 dev <usb-interface>
#   macOS:  sudo ifconfig <usb-interface> 192.168.205.2 netmask 255.255.255.0
set -e

HOST=${1:-root@192.168.205.1}
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

if [ ! -f "$DIR/Services.app" ]; then
	echo "Services.app not found next to this script" >&2
	exit 1
fi

echo "Installing pbjb services on $HOST ..."
cat "$DIR/Services.app" | ssh \
	-o StrictHostKeyChecking=accept-new \
	-o HostKeyAlgorithms=+ssh-rsa \
	-o PubkeyAcceptedAlgorithms=+ssh-rsa \
	"$HOST" 'cat > /tmp/pbjb.app && sh /tmp/pbjb.app --b300'
