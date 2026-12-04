# PBJB for PocketBook B300 (and B288)

Linux server daemons for PocketBook readers. This tree carries the B300
(SUN8IW15 / kernel 4.9) port: the stock Dirty COW jailbreak no longer works
there, so B300 uses the `iv2sh WriteConfig` developer-mode primitive
(CVE-2025-1424) for phase 1 and a PC-side install over the developer SSH for
phase 2.

Repo: https://github.com/patapon888/RePBJB

## Supported devices

| Generation | SoC      | Kernel   | Examples                          | Phase 1 |
|------------|----------|----------|-----------------------------------|---------|
| B288       | SUN8IW10 | 3.10.x   | InkPad 3, Basic 4, ...            | Dirty COW (CVE-2016-5195) |
| B300       | SUN8IW15 | 4.9.56+  | Era Color (PB700K3), InkPad Color 3 (PB743K3) | `iv2sh WriteConfig` (CVE-2025-1424) |

## B300 installation

### Phase 1 — enable developer mode

1. Copy `Jailbreak.app` to the device's `applications/` folder (USB file
   transfer or SD card) and open it from the library.
2. Choose **Yes**. The app runs
   `/usr/cramfs/bin/iv2sh WriteConfig /mnt/secure/developer_mode privesc 1`
   and reboots on request.
3. After reboot the device exposes a USB RNDIS interface at `192.168.205.1`
   and starts the stock developer-mode dropbear on it.

Set the PC side of the USB link:

```console
# Linux
sudo ip addr add 192.168.205.2/24 dev <usb-interface>
# macOS
sudo ifconfig <usb-interface> 192.168.205.2 netmask 255.255.255.0
```

> The stock developer-mode dropbear accepts connections with **no
> credentials** ("none" auth). pbjb replaces it as soon as services are
> installed, but do not leave the device in this state longer than needed.

### Phase 2 — install services

From this directory:

```console
./install-b300.sh
```

This runs the two stages separately, like original pbjb:

```console
cat Jailbreak.app | ssh root@192.168.205.1 \
    'cat > /tmp/jb.app && sh /tmp/jb.app --install-root'
cat Services.app | ssh root@192.168.205.1 \
    'cat > /tmp/pbjb.app && sh /tmp/pbjb.app --b300'
```

`Jailbreak.app` installs only the SUID helper (`/bin/pbjbsu`, with
`/mnt/secure/su` a symlink to it). `Services.app` installs only the daemons,
settings menu and boot hook, and refuses to run until the helper exists.

The installer:

- extracts pbjb to `/mnt/secure`
`Services.app` expects the root helper from stage 1. `Jailbreak.app` installs
pbjb's `su` as `/bin/pbjbsu` (SUID root) and makes `/mnt/secure/su` a symlink
to it. It is deliberately **not** installed as a real file on `/mnt/secure`:
on B300/6.10 that partition has no immutable flag and SUID bits there do not
survive. The stock busybox `su` stays available at `/bin/su`; pbjb's helper
does not shadow it.
- remounts `/` read-write only while writing `/bin/pbjbsu` and the boot hook
- adds a boot hook to `/etc/init.d/usb`
- keeps existing `/mnt/secure/etc/passwd`, `*.conf`, firewall and the ECDSA
  host key across upgrades

Reboot once more.

### After installation

- SSH: **port 22 and 2221**, user `root`, password from
  `/mnt/ext1/rootpassword.txt` (a random one is generated if the file does not
  exist). Password changes are done from the reader's *Rooted device settings*.
- SSH is **dropbear 2024.85** with pbjb's `-Y` master password and `-H`
  forced-home patches, so all the old flags (`-B -Y -H`) are available and
  PTY, `sftp` and `scp` work. Modern clients negotiate the **ECDSA host key**
  without `-o HostKeyAlgorithms=ssh-rsa`: `ssh root@<device-ip>`
- Home is `/mnt/secure`.
- Services: SMB (445/139), FTP (21), HTTP/WebDAV (80), plus the usual
  pbjb tools in `/mnt/secure/bin`.

pbjb's dropbear replaces the stock developer-mode dropbear on port 22 (the
stock one is stopped at boot). If pbjb's sshd cannot start, the init script
falls back to the stock dropbear so the device stays reachable.

### Uninstall

```console
cat Services.app | ssh root@<device-ip> 'cat > /tmp/pbjb.app && sh /tmp/pbjb.app --b300 --uninstall'
```

This removes the services, `/bin/pbjbsu` and the boot hook. It does not remove
`/mnt/secure/developer_mode`; delete that file to disable the stock developer
mode too.

### Notes

- A firmware update rewrites the rootfs and normally clears `/mnt/secure`.
  Reinstall afterwards.
- The B300 boot hook lives in `/etc/init.d/usb`. `runonce/` is not used:
  `chattr +i` is not supported on the B300 `/mnt/secure` mount.
- Kernel modules for 4.9.56+ are in `svc/etc/mod/4.9.56+` (prebuilt). Rebuild
  with `make modules-b300` if you have a `../kernel-b300` tree.

## B288 installation

B288 still uses the original two-app flow:

1. Copy `Jailbreak.app` and `Services.app` to `applications/`.
2. Open `Jailbreak.app`; it uses Dirty COW to install a SUID `su` and reboots.
3. Open `Services.app` to install services.

## Building

The SSH binary is built separately (dropbear 2024.85 + `patches/dropbear-2024.85-pbjb.patch`):

```console
./build-dropbear.sh
```

This needs the ARM musl toolchain below in `$PATH`; it replaces
`svc/bin/dropbear` with a static build.

This tree uses both the PocketBook SDK for dynamic linking and a static musl
libc cross compiler for critical services (ssh and smb).

- Static musl: https://toolchains.bootlin.com/downloads/releases/toolchains/armv7-eabihf/tarballs/armv7-eabihf--musl--stable-2018.11-1.tar.bz2
- PocketBook SDK: https://github.com/ezdiy/pocketbook-sdk5/archive/master.tar.gz

Unpack both, add their `bin/` to `$PATH`, then:

```console
make
```

or use the Docker image:

```console
./rundocker.sh
```

Prebuilt service binaries and the B300 modules are committed, so packaging
`Jailbreak.app`/`Services.app` does not require the toolchains:

```console
make -o su -o jailbreak Jailbreak.app Services.app
```
