clear
11;rgb:1f1f/1f1f/1f1f
clear
cd ~/tp-arm64-busybox
echo 'export KERNEL_VERSION=7.3.8' >> scripts/env.sh 
clear
cat > scripts/build-kernel.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

cd "$BUILD"
if [ ! -d "linux-$KERNEL_VERSION" ]; then
  wget -nc "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$KERNEL_VERSION.tar.xz"
  tar xf "linux-$KERNEL_VERSION.tar.xz"
fi
cd "linux-$KERNEL_VERSION"

make defconfig            
make -j"$JOBS" Image
cp arch/arm64/boot/Image "$BUILD/Image"
cp .config "$REPO/config/kernel-qemu.config"
EOF

chmod +x scripts/build-kernel.sh
./scripts/build-kernel.sh
make
sudo poweroff
sudo apt install -y build-essential crossbuild-essential-arm64 git bc bison flex   libssl-dev libelf-dev libncurses-dev cpio xz-utils wget file pkg-config re2c   qemu-system-arm
clear
aarch64-linux-gnu-gcc --version
qemu-system-aarch64 --version
clear
mkdir -p ~/build ~/tp-arm64-busybox/{scripts,config,rootfs,docs}
cd ~/tp-arm64-busybox/
git init 
echo "*.cpio.gz" > .gitignore
clear
cat > scripts/env.sh << 'EOF'
export ARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export BUILD=~/build
export REPO=~/tp-arm64-busybox
export JOBS=$(nproc)
EOF

cd
sudo apt install tmux
clear
tmux new -s build
cd ~/tp-arm64-busybox
nrpoc
clear
nproc
./scripts/build-kernel.sh 
file ~/build/Image
clear
file ~/build/Image
grep -E "CONFIG_VIRTIO_NET=|CONFIG_BLK_DEV_INITRD=|CONFIG_DEVTMPFS=" config/kernel-qemu.config
clear
qemu-system-aarch64 -M virt -cpu cortex-a57 -m 512 -nographic   -kernel ~/build/Image -append "console=ttyAMA0"
clear
curl http://localhost:8080
apt install curl
sudo apt install curl 
clear
curl http://localhost:8080
clear
tmux new -s build
clear
git add . && git commit -m "Étape 2 : compilation noyau arm64"
git
git add
cd ~/tp-arm64-busybox/
clear
git add . && git commit -m "Étape 2 : compilation noyau arm64"
git config --global user.email "louis.deterne@laplateforme.io"
git config --global user.name "louis-deterne"
git add . && git commit -m "Étape 2 : compilation noyau arm64"
clear
echo 'export BUSYBOX_VERSION=1.36.1' >> scripts/env.sh 
cat > scripts/build-busybox.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

cd "$BUILD"
if [ ! -d "busybox-$BUSYBOX_VERSION" ]; then
  wget -nc "https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2"
  tar xf "busybox-$BUSYBOX_VERSION.tar.bz2"
fi
cd "busybox-$BUSYBOX_VERSION"

make defconfig
sed -i 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
sed -i 's/^CONFIG_TC=y/# CONFIG_TC is not set/' .config
yes "" | make oldconfig

make -j"$JOBS"
rm -rf "$BUILD/rootfs"
make CONFIG_PREFIX="$BUILD/rootfs" install
cp .config "$REPO/config/busybox.config"
EOF

chmod +x scripts/build-busybox.sh
clear
./scripts/build-busybox.sh
file ~/build/rootfs/bin/busybox
ls ~/build/rootfs ~/build/rootfs/bin | head -30
sed -i 's/^yes "" | make oldconfig/{ yes "" || true; } | make oldconfig/' scripts/build-busybox.sh
grep oldconfig scripts/build-busybox.sh
./scripts/build-busybox.sh
file ~/build/rootfs/bin/busybox
ls ~/build/rootfs ~/build/rootfs/bin | head -30
git add . && git commit -m "Étape 3 : BusyBox statique arm64"
cd ~/tp-arm64-busybox
cat > rootfs/init << 'EOF'
#!/bin/sh
# /init : premier processus (PID 1) lancé par le noyau from initramfs

mount -t devtmpfs devtmpfs /dev
exec 0</dev/console 1>/dev/console 2>&1   # le noyau ne fournit pas de console if /dev empty dans l'archive
mount -t proc     proc     /proc
mount -t sysfs    sysfs    /sys
mount -t tmpfs    tmpfs    /tmp
hostname arm64-busybox

echo "=== Boot OK : $(uname -sr) sur $(uname -m) ==="

# PID 1 doit jamais se terminer : relance du shell s'il est quitté
while true; do
  setsid cttyhack sh
  echo "Shell terminé, relance..."
done
EOF

chmod +x rootfs/init
clear
cat > scripts/build-initramfs.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

STAGING="$BUILD/staging"
rm -rf "$STAGING"
cp -a "$BUILD/rootfs" "$STAGING"
rm -f "$STAGING/linuxrc"
mkdir -p "$STAGING"/{dev,proc,sys,tmp,etc,root}
cp -a "$REPO/rootfs/." "$STAGING/"        

cd "$STAGING"
find . | cpio -o -H newc -R root:root | gzip -9 > "$BUILD/initramfs.cpio.gz"
ls -lh "$BUILD/initramfs.cpio.gz"
EOF

chmod +x scripts/build-initramfs.sh
clear
./scripts/build-initramfs.sh
cat > scripts/run-qemu.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

qemu-system-aarch64 -M virt -cpu cortex-a57 -m 512 -nographic \
  -kernel "$BUILD/Image" \
  -initrd "$BUILD/initramfs.cpio.gz" \
  -append "console=ttyAMA0 rdinit=/init"
EOF

chmod +x scripts/run-qemu.sh
./scripts/run-qemu.sh
clear
git add . && git commit -m "Étape 4 : /init + initramfs, boot QEMU OK"
clear
./scripts/build-initramfs.sh
clear
./scripts/run-qemu.sh
clear
cat > scripts/run-qemu.sh << 'EOF'


clear
cat > scripts/run-qemu.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

qemu-system-aarch64 -M virt -cpu cortex-a57 -m 512 -nographic \
  -kernel "$BUILD/Image" \
  -initrd "$BUILD/initramfs.cpio.gz" \
  -append "console=ttyAMA0 rdinit=/init" \
  -netdev user,id=net0,hostfwd=tcp::8080-:80 \
  -device virtio-net-device,netdev=net0
EOF

cat > rootfs/init << 'EOF'
#!/bin/sh
# /init : premier processus (PID 1) lancé par le kernel depuis l'initramfs

mount -t devtmpfs devtmpfs /dev
exec 0</dev/console 1>/dev/console 2>&1   # le kernel ne fournit pas de console if /dev empty
mount -t proc     proc     /proc
mount -t sysfs    sysfs    /sys
mount -t tmpfs    tmpfs    /tmp
hostname arm64-busybox

# Réseau (QEMU user/NAT : IP fixe 10.0.2.15, gateway 10.0.2.2)
ip link set lo up
ip link set eth0 up
ip addr add 10.0.2.15/24 dev eth0
ip route add default via 10.0.2.2

echo "=== Boot OK : $(uname -sr) sur $(uname -m) ==="

while true; do
  setsid cttyhack sh
  echo "Shell terminé, relance..."
done
EOF

clear
./scripts/build-initramfs.sh
./scripts/run-qemu.sh 
clear
nano rootfs/init 
./scripts/run-qemu.sh 
./scripts/build-initramfs.sh
./scripts/run-qemu.sh 
clear
git add . && git commit -m "Étape 5 : réseau VirtIO + hostfwd"
clear
echo 'export PHP_VERSION=8.5.13' >> scripts/env.sh
cat > scripts/build-php.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

cd "$BUILD"
if [ ! -d "php-$PHP_VERSION" ]; then
  wget -nc "https://www.php.net/distributions/php-$PHP_VERSION.tar.gz"
  tar xf "php-$PHP_VERSION.tar.gz"
fi
cd "php-$PHP_VERSION"

# --disable-all : aucune extension optionnelle
./configure --host=aarch64-linux-gnu --prefix=/usr \
  --disable-all --enable-cgi --disable-cli --disable-phpdbg --without-pear \
  LDFLAGS="-static"

make -j"$JOBS" EXTRA_LDFLAGS_PROGRAM="-all-static"   # -all-static : force libtool à link tout en statique
aarch64-linux-gnu-strip -o "$BUILD/php-cgi" sapi/cgi/php-cgi
EOF

chmod +x scripts/build-php.sh
./scripts/build-php.sh
file ~/build/php-cgi
clear
file ~/build/php-cgi
ls -lh ~/build/php-cgi
clear
sed -i 's|^cd "\$STAGING"|install -D -m 755 "$BUILD/php-cgi" "$STAGING/usr/bin/php-cgi"\n\ncd "$STAGING"|' scripts/build-initramfs.sh
grep -n php-cgi scripts/build-initramfs.sh
./scripts/build-initramfs.sh
clear
./scripts/run-qemu.sh
clear
git add . && git commit -m "Étape 6 : php-cgi statique arm64"
sudo nano /etc/network/interfaces
ip a
celar
clear
celar
ip a
clear
ip a
clear
cd ~/tp-arm64-busybox
clear
grep -E "HTTPD_CGI|SCRIPT_INTERPR" config/busybox.config
kdir -p rootfs/etc rootfs/var/www rootfs/usr/lib
mkdir -p rootfs/etc rootfs/var/www rootfs/usr/lib
clear
cat > rootfs/etc/httpd.conf << 'EOF'
I:index.php

*.php:/usr/bin/php-cgi
EOF

cat > rootfs/usr/lib/php.ini << 'EOF'
expose_php = Off
display_errors = Off
log_errors = On
error_log = /tmp/php_errors.log
date.timezone = Europe/Paris
disable_functions = exec,shell_exec,system,passthru,popen,proc_open
EOF

cat > rootfs/var/www/index.php << 'EOF'
<?php
echo "<h1>Linux embarqué ARM64</h1>";
echo "<p>Machine : " . php_uname('n') . " (" . php_uname('m') . ")</p>";
echo "<p>Noyau : " . php_uname('r') . "</p>";
echo "<p>PHP " . PHP_VERSION . "</p>";
echo "<p>Date : " . date('d/m/Y H:i:s') . "</p>";
echo "<p>Uptime : " . round((float) file_get_contents('/proc/uptime')) . " s</p>";
echo "<p>Votre IP vue par le serveur : " . htmlspecialchars($_SERVER['REMOTE_ADDR']) . "</p>";
EOF

cat > rootfs/init << 'EOF'
#!/bin/sh
# /init : premier processus (PID 1
mount -t devtmpfs devtmpfs /dev
exec 0</dev/console 1>/dev/console 2>&1
mount -t proc     proc     /proc
mount -t sysfs    sysfs    /sys
mount -t tmpfs    tmpfs    /tmp
hostname arm64-busybox

ip link set lo up
ip link set eth0 up
ip addr add 10.0.2.15/24 dev eth0
ip route add default via 10.0.2.2

httpd -h /var/www -c /etc/httpd.conf -u 33:33

echo "=== Boot OK : $(uname -sr) sur $(uname -m) ==="

while true; do
  setsid cttyhack sh
  echo "Shell terminé, relance..."
done
EOF

./scripts/build-initramfs.sh
./scripts/run-qemu.sh
clear
./scripts/run-qemu.sh
exit
git add . && git commit -m "Étape 10 : carte SD + overlay disable-bt (console série)"
cd ~/tp-arm64-busybox/
git add . && git commit -m "Étape 10 : carte SD + overlay disable-bt (console série)"
clear
cd ~/tp-arm64-busybox
install -D -m 755 ~/build/busybox-1.36.1/examples/udhcp/simple.script rootfs/usr/share/udhcpc/default.script
head -20 rootfs/usr/share/udhcpc/default.script
clear
cat > rootfs/init << 'EOF'
#!/bin/sh
# /init : premier processus (PID 1) lancé par le noyau depuis l'initramfs

mount -t devtmpfs devtmpfs /dev
if (: </dev/console) 2>/dev/null; then
  exec 0</dev/console 1>/dev/console 2>&1
fi
mount -t proc     proc     /proc
mount -t sysfs    sysfs    /sys
mount -t tmpfs    tmpfs    /tmp
hostname arm64-busybox
ip link set lo up

IFACE=""
for t in 1 2 3 4 5 6 7 8 9 10; do
  for i in /sys/class/net/*; do
    n=${i##*/}
    [ "$n" != lo ] && IFACE=$n && break
  done
  [ -n "$IFACE" ] && break
  sleep 1
done
if [ -n "$IFACE" ]; then
  ip link set "$IFACE" up
  udhcpc -i "$IFACE" -b -t 5 -T 3 -s /usr/share/udhcpc/default.script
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
EOF

sh -n rootfs/init && echo "syntaxe OK"
cat > scripts/run-qemu-rpi.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

qemu-system-aarch64 -M raspi3b -m 1G -nographic \
  -kernel "$BUILD/rpi/kernel8.img" \
  -dtb "$BUILD/rpi/rpi3b-qemu.dtb" \
  -initrd "$BUILD/initramfs.cpio.gz" \
  -append "earlycon=pl011,mmio32,0x3f201000 console=ttyAMA0,115200 rdinit=/init" \
  -drive file="$BUILD/sdcard.img",if=sd,format=raw \
  -netdev user,id=net0,hostfwd=tcp::8080-:80 \
  -device usb-net,netdev=net0
EOF

clear
./scripts/build-initramfs.sh
./scripts/build-sdcard.sh
clear
curl http://localhost:8080/index.php
clear
./scripts/run-qemu.sh
clear
cd ~/tp-arm64-busybox
sed -i 's|^  udhcpc -i





clear
git add . && git commit -m "Étape 11 : DHCP udhcpc, même rootfs QEMU virt + Pi"
cd ~/tp-arm64-busybox
sed -i 's|^  udhcpc -i "\$IFACE".*|&\n  ntpd -p pool.ntp.org   # ajout du RTP 
grep -n "udhcpc\|ntpd" rootfs/init
sh -n rootfs/init && echo "syntaxe OK"OK"
clear
cd ~/tp-arm64-busybox
sed -i 's|^  udhcpc -i "\$IFACE".*|&\n  ntpd -p pool.ntp.org   # ajout RTC
grep -n "udhcpc\|ntpd" rootfs/init
sh -n rootfs/init && echo "syntaxe OK"


EOF
OEF
clear
./scripts/build-initramfs.sh && ./scripts/build-sdcard.sh && ./scripts/run-qemu-rpi.sh
clear
cd ~/tp-arm64-busybox
sed -i 's|^  udhcpc -i "\$IFACE".*|&\n  ntpd -p pool.ntp.org   # pas de RTC sur le Pi : heure récupérée par NTP|' rootfs/init
grep -n "udhcpc\|ntpd" rootfs/init
sh -n rootfs/init && echo "syntaxe OK"
clear
./scripts/build-initramfs.sh && ./scripts/build-sdcard.sh && ./scripts/run-qemu-rpi.sh
clear
git add . && git commit -m "Étape 11 : DHCP + NTP, livrable final émulé"
clear
clear
curl http://localhost:8080/
curl -I http://localhost:8080/
clear
curl -I http://localhost:8080/index.php
curl http://localhost:8080/index.php
curl -I http://localhost:8080/index.php
exec 3<>/dev/tcp/localhost/8080
printf 'GET /index.php HTTP/1.0\r\n\r\n' >&3
head -n 6 <&3 | cat -A
exec 3>&-
cd ~/tp-arm64-busybox
echo 'cgi.force_redirect = 0   ; httpd BusyBox ne fournit pas REDIRECT_STATUS ; php-cgi hors de la racine web' >> rootfs/usr/lib/php.ini
./scripts/build-initramfs.sh
curl http://localhost:8080/index.php
clear
curl http://localhost:8080/index.php
curl -I http://localhost:8080/index.php
curl http://localhost:8080/
git add . && git commit -m "Étape 7 : php-cgi via httpd (fix cgi.force_redirect)"
grep -n "index_page\|ch == 'I'" ~/build/busybox-1.36.1/networking/httpd.c | head -20
clear
sed -n '2405,2445p;2600,2635p' ~/build/busybox-1.36.1/networking/httpd.c
cd ~/tp-arm64-busybox
sed -i '/^I:/d' rootfs/etc/httpd.conf
cat > rootfs/var/www/index.html << 'EOF'
<!DOCTYPE html>
<meta http-equiv="refresh" content="0; url=/index.php">
<a href="/index.php">Accueil</a>
EOF

./scripts/build-initramfs.sh
ip a
git add . && git commit -m "Étape 7 : page PHP accessible depuis le réseau (livrable S2)"
clearr
clear
ss -tlnp | grep 8080
clear
curl -i http://localhost:8080/t.php
git add . && git commit -m "Étape 8 : vérifs sécurité"
clear
df -h 
clear
cd ~/tp-arm64-busybox
cat > scripts/build-kernel-rpi.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/env.sh"

cd "$BUILD"
[ -d linux-rpi ] || git clone --depth=1 https://github.com/raspberrypi/linux linux-rpi
cd linux-rpi
git rev-parse HEAD > "$REPO/config/kernel-rpi.commit"

make bcm2711_defconfig    # config officielle 64 bits (Pi 3, 3+, 4, 400, Zero 2 W)

./scripts/config --enable USB_USBNET --enable USB_NET_SMSC95XX --enable USB_NET_CDCETHER
make olddefconfig

make -j"$JOBS" Image dtbs
mkdir -p "$BUILD/rpi"
cp arch/arm64/boot/Image "$BUILD/rpi/kernel8.img"
cp arch/arm64/boot/dts/broadcom/bcm2710-rpi-3-b*.dtb "$BUILD/rpi/"
cp .config "$REPO/config/kernel-rpi.config"
EOF

chmod +x scripts/build-kernel-rpi.sh
tmux new -s rpi
cd ~/tp-arm64-busybox/
clear
ls 
cleatr
clear
gh auth laungh
sudo apt install -y git gh
clear
gh auth laungh
gh auth launch
clear
gh auth login
