#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
grep -Fxq 'radxa,rock-5c' < <(tr '\0' '\n' </proc/device-tree/compatible) || { echo 'Expected Radxa ROCK 5C' >&2; exit 1; }
[[ $EUID -eq 0 ]] || { echo 'Run with sudo' >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
base=/usr/lib/linux-image-$(uname -r)/rockchip/rk3588s-rock-5c.dtb
overlays=(whisplay-plus-io whisplay-plus-display)
case "${1:-}" in
    --audio) overlays+=(whisplay-plus-audio) ;;
    "") ;;
    *) echo "Usage: $0 [--audio]" >&2; exit 1 ;;
esac
if [[ ! -x /usr/bin/unclutter-xfixes ]]; then
    if ! apt-cache show unclutter-xfixes >/dev/null 2>&1; then
        apt-get update
    fi
    apt-get install -y --no-install-recommends unclutter-xfixes
fi
for name in "${overlays[@]}"; do
    source=$name.dts
    dtc -@ -I dts -O dtb -o "$work/${source%.dts}.dtbo" "$source"
done
fdtoverlay -i "$base" -o "$work/check.dtb" "$work"/*.dtbo
mkdir "$work/panel"
cp ../../display/driver/{Makefile,st7701p_pisugar.c} "$work/panel/"
make -C "/lib/modules/$(uname -r)/build" M="$work/panel" modules
install -D -m 644 "$work/panel/st7701p_pisugar.ko" "/lib/modules/$(uname -r)/extra/st7701p_pisugar.ko"
if ! grep -Eq '^CONFIG_TOUCHSCREEN_GOODIX=[ym]$' "/boot/config-$(uname -r)"; then
    mkdir "$work/touch"
    bash ./build-touch.sh "$work/touch"
    install -D -m 644 "$work/touch/whisplay-gt911.ko" "/lib/modules/$(uname -r)/extra/whisplay-gt911.ko"
fi
if [[ ${1:-} == --audio ]]; then
    mkdir "$work/sound"
    cp ../../luckfox/sound/{Makefile,*.c,*.h} "$work/sound/"
    make -C "/lib/modules/$(uname -r)/build" M="$work/sound" modules
    install -D -m 644 "$work/sound/snd-soc-whisplay-plus.ko" "/lib/modules/$(uname -r)/extra/snd-soc-whisplay-plus.ko"
fi
depmod -a
install -m 644 "$work"/*.dtbo /boot/dtbo/
if [[ ${1:-} != --audio && -f /boot/dtbo/whisplay-plus-audio.dtbo ]]; then
    mv /boot/dtbo/whisplay-plus-audio.dtbo /boot/dtbo/whisplay-plus-audio.dtbo.disabled
fi
u-boot-update
for name in "${overlays[@]}"; do
    grep -Fq "/$name.dtbo" /boot/extlinux/extlinux.conf || { echo "Missing boot overlay $name" >&2; exit 1; }
done
install -D -m 644 whisplay-touch-cursor.desktop /etc/xdg/autostart/whisplay-touch-cursor.desktop
echo 'Reboot to activate Whisplay Plus.'
