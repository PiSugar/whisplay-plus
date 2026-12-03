#!/bin/sh
# Invoked on the target by install-adb.sh after transfer verification.
set -eu
cd "$(dirname "$0")"
mode=${1:-stock}
test "$(tr -d '\000' </proc/device-tree/model)" = "Luckfox Lyra Zero W"
test "$(uname -r)" = 6.1.99
boot=$(readlink -f /dev/block/by-name/boot)
test "$boot" = /dev/mmcblk0p2
test "$(cat /sys/class/block/mmcblk0p2/size)" = 24576
sha256sum -c SHA256SUMS
backup=/var/lib/whisplay-plus/backup
mkdir -p "$backup"
hash_prefix() { head -c "$1" "$boot" | sha256sum | cut -d' ' -f1; }
stock=513c35e6c04aed9c24b222a4d9dc335f342dc42880ae6df0f75d2ee392675dd8
size=$(wc -c < boot.img)
test "$size" -le 12582912
expected=$(sha256sum boot.img | cut -d' ' -f1)
current=$(hash_prefix "$size")
if [ "$current" != "$expected" ] && [ "$(hash_prefix 8109568)" != "$stock" ] && [ "$mode" != replace ]; then
    echo 'Boot differs from the stock 261020 release. Inspect before using --replace-boot.' >&2
    exit 1
fi
if [ ! -e "$backup/boot.img" ]; then
    dd if="$boot" of="$backup/boot.tmp" bs=1M
    cmp "$boot" "$backup/boot.tmp"
    mv "$backup/boot.tmp" "$backup/boot.img"
fi
for item in /etc/asound.conf /etc/init.d/S99whisplay-daemon; do
    if [ -f "$item" ] && [ ! -e "$backup/${item##*/}" ]; then cp -p "$item" "$backup/"; fi
done
install -D -m 644 snd-soc-whisplay-plus.ko /lib/modules/6.1.99/extra/snd-soc-whisplay-plus.ko
install -D -m 644 whisplay_sensors.py /usr/share/whisplay-plus/whisplay_sensors.py
install -D -m 755 whisplay-hardware /usr/bin/whisplay-hardware
install -m 644 asound.conf /etc/asound.conf
install -m 755 S35whisplay-plus /etc/init.d/S35whisplay-plus
if [ -f /etc/init.d/S99whisplay-daemon ]; then
    mv /etc/init.d/S99whisplay-daemon "$backup/disabled-S99whisplay-daemon"
fi
if [ "$current" != "$expected" ]; then
    dd if=boot.img of="$boot" bs=1M conv=notrunc
    sync
    test "$(hash_prefix "$size")" = "$expected"
fi
sync
echo 'Whisplay Hat+ installed. Reboot to activate.'
