# tp-arm64-busybox

Linux embarqué ARM64 construit à la main, sans Buildroot ni Yocto : un noyau, BusyBox statique, un script `/init` et PHP en CGI. Le système démarre dans QEMU (machine `virt`), puis sur un Raspberry Pi 3B émulé (machine `raspi3b`), et sert une page PHP accessible depuis le réseau.

## Comment ça marche

1. **Compilation croisée** : tout est compilé sur une VM Debian x86_64 avec `aarch64-linux-gnu-gcc`, qui produit du code ARM64.
2. **Noyau** : noyau mainline 7.3.8 (`defconfig`) pour QEMU, noyau Raspberry Pi 6.18 (`bcm2711_defconfig`) pour le Pi.
3. **BusyBox statique** : un seul binaire fournit `sh`, `mount`, `ip`, `udhcpc`, `ntpd`, `httpd`… Il est statique car le système ne contient aucune bibliothèque.
4. **initramfs** : une archive cpio compressée que le noyau décompresse en RAM. C'est le seul système de fichiers, il n'y a pas de disque.
5. **/init (PID 1)** : monte `/dev`, `/proc`, `/sys`, `/tmp`, configure le réseau par DHCP, règle l'heure avec NTP, lance `httpd`, puis ouvre un shell. Il ne se termine jamais, sinon le noyau plante.
6. **Web** : `httpd` (BusyBox) tourne sous l'UID 33. Pour chaque fichier `.php`, il lance `php-cgi` (CGI) et renvoie sa sortie au navigateur.
7. **Accès réseau** : QEMU fait un NAT et redirige le port 8080 de la machine hôte vers le port 80 du système ARM64.
8. **Raspberry Pi** : la carte SD contient une partition FAT32 avec le firmware, le noyau, le Device Tree, l'initramfs, `config.txt` et `cmdline.txt`.

```
Navigateur → hôte:8080 → QEMU (hostfwd) → :80 httpd (uid 33) → php-cgi → HTML
```

## Arborescence

```
tp-arm64-busybox/
├── scripts/   env.sh, build-*.sh, run-qemu*.sh
├── config/    configs noyau et BusyBox, config.txt, cmdline.txt
└── rootfs/    init, etc/httpd.conf, usr/lib/php.ini, var/www/, usr/share/udhcpc/
```

## Prérequis

Debian 13 :

```bash
sudo apt install -y crossbuild-essential-arm64 qemu-system-arm \
  build-essential bc bison flex libssl-dev wget git cpio \
  dosfstools mtools fdisk device-tree-compiler
```

## Utilisation

```bash
source scripts/env.sh

scripts/build-kernel.sh
scripts/build-busybox.sh
scripts/build-php.sh
scripts/build-initramfs.sh
scripts/run-qemu.sh
```

Raspberry Pi 3B émulé :

```bash
scripts/build-kernel-rpi.sh
scripts/build-sdcard.sh
scripts/run-qemu-rpi.sh
```

La page est ensuite accessible sur `http://<IP de l'hôte>:8080`. Pour quitter QEMU : `Ctrl+A` puis `X`.

## Sécurité

- `httpd` tourne sous l'UID 33, pas en root.
- `php.ini` : `expose_php=Off`, `display_errors=Off`, et `exec`, `system`, `shell_exec`, `passthru`, `popen`, `proc_open` sont désactivées.
- `cgi.force_redirect=0` est sans risque ici, car `php-cgi` est dans `/usr/bin`, hors du dossier web `/var/www`.

## Limites

- Le Raspberry Pi est émulé, pas testé sur une vraie carte. `sdcard.img` peut être copiée sur une carte SD avec `dd`.
- Pas de HTTPS, pas de système de fichiers persistant.

## Scripts

<details>
<summary><code>scripts/env.sh</code></summary>

```bash
export ARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export BUILD=~/build
export REPO=~/tp-arm64-busybox
export JOBS=$(nproc)
export KERNEL_VERSION=7.3.8
export BUSYBOX_VERSION=1.36.1
export PHP_VERSION=8.5.13
export PATH="$PATH:/usr/sbin:/sbin"
```
</details>

<details>
<summary><code>scripts/build-kernel.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
mkdir -p "$BUILD" && cd "$BUILD"
if [ ! -d "linux-$KERNEL_VERSION" ]; then
  wget -q "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$KERNEL_VERSION.tar.xz"
  tar xf "linux-$KERNEL_VERSION.tar.xz"
fi
cd "linux-$KERNEL_VERSION"
make defconfig
make -j"$JOBS" Image
cp arch/arm64/boot/Image "$BUILD/Image"
cp .config "$REPO/config/kernel-qemu.config"
```
</details>

<details>
<summary><code>scripts/build-busybox.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
mkdir -p "$BUILD" && cd "$BUILD"
if [ ! -d "busybox-$BUSYBOX_VERSION" ]; then
  wget -q "https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2"
  tar xf "busybox-$BUSYBOX_VERSION.tar.bz2"
fi
cd "busybox-$BUSYBOX_VERSION"
make defconfig
sed -i 's/^# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
sed -i 's/^CONFIG_TC=y/# CONFIG_TC is not set/' .config
{ yes "" || true; } | make oldconfig
make -j"$JOBS"
rm -rf "$BUILD/rootfs"
make CONFIG_PREFIX="$BUILD/rootfs" install
cp .config "$REPO/config/busybox.config"
```
</details>

<details>
<summary><code>scripts/build-php.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
mkdir -p "$BUILD" && cd "$BUILD"
if [ ! -d "php-$PHP_VERSION" ]; then
  wget -q "https://www.php.net/distributions/php-$PHP_VERSION.tar.xz"
  tar xf "php-$PHP_VERSION.tar.xz"
fi
cd "php-$PHP_VERSION"
./configure --host=aarch64-linux-gnu --prefix=/usr \
  --disable-all --enable-cgi --disable-cli --disable-phpdbg \
  --without-pear LDFLAGS="-static"
make -j"$JOBS" EXTRA_LDFLAGS_PROGRAM="-all-static"
aarch64-linux-gnu-strip sapi/cgi/php-cgi -o "$BUILD/php-cgi"
```
</details>

<details>
<summary><code>scripts/build-initramfs.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
STAGING="$BUILD/staging"
rm -rf "$STAGING"
cp -a "$BUILD/rootfs" "$STAGING"
rm -f "$STAGING/linuxrc"
mkdir -p "$STAGING"/{dev,proc,sys,tmp,etc,root}
cp -a "$REPO/rootfs/." "$STAGING/"
install -D -m 755 "$BUILD/php-cgi" "$STAGING/usr/bin/php-cgi"
chmod 755 "$STAGING/init"
cd "$STAGING"
find . | cpio -o -H newc -R root:root | gzip -9 > "$BUILD/initramfs.cpio.gz"
```
</details>

<details>
<summary><code>scripts/run-qemu.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
qemu-system-aarch64 -M virt -cpu cortex-a57 -m 512 -nographic \
  -kernel "$BUILD/Image" \
  -initrd "$BUILD/initramfs.cpio.gz" \
  -append "console=ttyAMA0 rdinit=/init" \
  -netdev user,id=net0,hostfwd=tcp::8080-:80 \
  -device virtio-net-device,netdev=net0
```
</details>

<details>
<summary><code>scripts/build-kernel-rpi.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
mkdir -p "$BUILD/rpi" && cd "$BUILD"
[ -d linux-rpi ] || git clone --depth=1 https://github.com/raspberrypi/linux linux-rpi
git -C linux-rpi rev-parse HEAD > "$REPO/config/kernel-rpi.commit"
cd linux-rpi
make bcm2711_defconfig
scripts/config -e USB_USBNET -e USB_NET_SMSC95XX -e USB_NET_CDCETHER
make olddefconfig
make -j"$JOBS" Image dtbs
cp arch/arm64/boot/Image "$BUILD/rpi/kernel8.img"
cp arch/arm64/boot/dts/broadcom/bcm2710-rpi-3-b*.dtb "$BUILD/rpi/"
cp arch/arm64/boot/dts/overlays/disable-bt.dtbo "$BUILD/rpi/"
cp .config "$REPO/config/kernel-rpi.config"
```
</details>

<details>
<summary><code>scripts/build-sdcard.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
RPI="$BUILD/rpi"
cd "$RPI"
FW=https://github.com/raspberrypi/firmware/raw/master/boot
for f in bootcode.bin start.elf fixup.dat; do
  [ -f "$f" ] || wget -q -O "$f" "$FW/$f"
done
fdtoverlay -i bcm2710-rpi-3-b.dtb -o rpi3b-qemu.dtb disable-bt.dtbo
cp "$BUILD/initramfs.cpio.gz" "$REPO/config/config.txt" "$REPO/config/cmdline.txt" .
rm -f boot.part sdcard.img
truncate -s 252M boot.part
mkfs.vfat -F 32 -n BOOT boot.part
mcopy -i boot.part bootcode.bin start.elf fixup.dat kernel8.img \
  bcm2710-rpi-3-b*.dtb initramfs.cpio.gz config.txt cmdline.txt ::
mmd -i boot.part ::overlays
mcopy -i boot.part disable-bt.dtbo ::overlays/
truncate -s 256M sdcard.img
echo 'start=8192, type=c, bootable' | sfdisk sdcard.img
dd if=boot.part of=sdcard.img bs=1M seek=4 conv=notrunc
sfdisk -l sdcard.img
mdir -i boot.part ::
```
</details>

<details>
<summary><code>scripts/run-qemu-rpi.sh</code></summary>

```bash
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
RPI="$BUILD/rpi"
qemu-system-aarch64 -M raspi3b -m 1G -nographic \
  -kernel "$RPI/kernel8.img" \
  -dtb "$RPI/rpi3b-qemu.dtb" \
  -initrd "$BUILD/initramfs.cpio.gz" \
  -append "earlycon=pl011,mmio32,0x3f201000 console=ttyAMA0,115200 rdinit=/init" \
  -drive file="$RPI/sdcard.img",if=sd,format=raw \
  -netdev user,id=net0,hostfwd=tcp::8080-:80 \
  -device usb-net,netdev=net0
```
</details>

<details>
<summary><code>rootfs/init</code></summary>

```sh
#!/bin/sh
mount -t devtmpfs devtmpfs /dev
if (: </dev/console) 2>/dev/null; then
  exec 0</dev/console 1>/dev/console 2>&1
fi
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t tmpfs tmpfs /tmp
hostname arm64-busybox
ip link set lo up

IFACE=""
for t in 1 2 3 4 5 6 7 8 9 10; do
  for n in /sys/class/net/*; do
    n=${n##*/}
    [ "$n" != "lo" ] && IFACE=$n && break
  done
  [ -n "$IFACE" ] && break
  sleep 1
done

if [ -n "$IFACE" ]; then
  ip link set "$IFACE" up
  udhcpc -i "$IFACE" -b -t 5 -T 3 -s /usr/share/udhcpc/default.script
  ntpd -p pool.ntp.org
else
  echo "ATTENTION : aucune interface réseau détectée"
fi

httpd -h /var/www -c /etc/httpd.conf -u 33:33
echo "=== Boot OK : $(uname -sr) sur $(uname -m) ==="

while true; do
  setsid cttyhack sh
  echo "Shell terminé, relance..."
  sleep 2
done
```
</details>

<details>
<summary><code>rootfs/etc/httpd.conf</code> et <code>rootfs/usr/lib/php.ini</code></summary>

```
*.php:/usr/bin/php-cgi
```

```ini
expose_php = Off
display_errors = Off
log_errors = On
error_log = /tmp/php_errors.log
date.timezone = Europe/Paris
disable_functions = exec,shell_exec,system,passthru,popen,proc_open
cgi.force_redirect = 0
```
</details>
