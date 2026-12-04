#!/bin/sh
# Install pbjb on a B300 PocketBook after Jailbreak.app has enabled developer
# mode and the device rebooted.
#
# Two separate stages, like original pbjb:
#   1. Jailbreak.app  -- installs the SUID root helper (/bin/pbjbsu)
#   2. Services.app   -- installs daemons, settings menu, boot hook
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

for f in Jailbreak.app Services.app; do
	if [ ! -f "$DIR/$f" ]; then
		echo "$f not found next to this script" >&2
		exit 1
	fi
done

SSH="ssh -o StrictHostKeyChecking=accept-new -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa"

echo "Stage 1/2: root helper (Jailbreak.app) on $HOST ..."
cat "$DIR/Jailbreak.app" | $SSH "$HOST" \
	'cat > /tmp/pbjb-jailbreak.app && sh /tmp/pbjb-jailbreak.app --install-root'

echo "Stage 2/2: services (Services.app) on $HOST ..."
cat "$DIR/Services.app" | $SSH "$HOST" \
	'cat > /tmp/pbjb.app && sh /tmp/pbjb.app --b300'

echo "Done. Reboot the device to start services."
