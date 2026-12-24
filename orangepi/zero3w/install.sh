#!/usr/bin/env bash
set -euo pipefail
start=$PWD
cd "$(dirname "$0")"
envfile=/boot/orangepiEnv.txt
audio=${WHISPLAY_SOUNDCARD_DIR:-../../../Whisplay/audio/whisplay-soundcard}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

case ${1:-} in
    --check) base=${2:?Supply a Zero 3W DTB}
        [[ $base == /* ]] || base=$start/$base ;;
    "")
        [[ $EUID == 0 ]] || { echo "Run with sudo" >&2; exit 1; }
        fdt=$(sed -n 's/^fdtfile=//p' "$envfile")
        [[ ${fdt##*/} == sun60i-a733-orangepi-zero3w.dtb ]] ||
            { echo "Expected Orange Pi Zero 3W (A733) in $envfile" >&2; exit 1; }
        base=/boot/dtb/$fdt
        if grep -Eq '^overlays=.*(opizero3w-lcd|a733-lcd|uart2|uart7|pwm0-3)' "$envfile"; then
            echo "Check conflicting LCD, UART or PWM overlays in $envfile" >&2
            exit 1
        fi ;;
    *) echo "Usage: $0 [--check path/to/board.dtb]" >&2; exit 2 ;;
esac

names=(whisplay-plus-io whisplay-plus-display)
blobs=()
for name in "${names[@]}"; do
    dtc -@ -I dts -O dtb -o "$work/$name.dtbo" "$name.dts"
    blobs+=("$work/$name.dtbo")
done
sound=whisplay-soundcard-orangepi-zero3w
if [[ -f "$audio/scripts/install.sh" && -f "$audio/src/dts/$sound.dts" ]]; then
    dtc -@ -I dts -O dtb -o "$work/$sound.dtbo" "$audio/src/dts/$sound.dts"
    blobs+=("$work/$sound.dtbo")
else
    echo "Missing A733 sound driver. Set WHISPLAY_SOUNDCARD_DIR (see README)." >&2
    exit 1
fi
fdtoverlay -i "$base" -o "$work/merged.dtb" "${blobs[@]}"
echo "All three overlays applied to $base"
[[ ${1:-} != --check ]] || exit 0

backup=$envfile.whisplay-$(date +%Y%m%d-%H%M%S)
cp "$envfile" "$backup"
echo "Boot configuration backup: $backup"
if ! grep -Eq "^user_overlays=(.*[[:space:]])?$sound([[:space:]]|$)" "$envfile" ||
   ! grep -q whisplaysound /proc/asound/cards; then
    WHISPLAY_PLATFORM=orangepi_zero3w bash "$audio/scripts/install.sh"
fi

# The stock 6.6.98 image omits CONFIG_KEYBOARD_GPIO.
modules=/lib/modules/$(uname -r)
if ! grep -q '^CONFIG_KEYBOARD_GPIO=y' "/boot/config-$(uname -r)" && ! modinfo gpio_keys >/dev/null 2>&1; then
    keys="$work/keys"
    mkdir "$keys"
    if [[ -n ${GPIO_KEYS_SOURCE:-} ]]; then
        cp "$GPIO_KEYS_SOURCE" "$keys/gpio_keys.c"
    else
        wget -O "$keys/gpio_keys.c" https://raw.githubusercontent.com/orangepi-xunlong/linux-orangepi/orange-pi-6.6-sun60iw2/drivers/input/keyboard/gpio_keys.c
    fi
    echo "40cdd6f14f27d63e8ecebb89755e2533739733a05ac7515f33524e926434eea9  $keys/gpio_keys.c" | sha256sum -c -
    echo 'obj-m += gpio_keys.o' > "$keys/Makefile"
    make -C "$modules/build" M="$keys" modules
    install -D -m644 "$keys/gpio_keys.ko" "$modules/extra/gpio_keys.ko"
    depmod -a
fi

if systemctl is-enabled --quiet whisplay-daemon.service 2>/dev/null ||
   systemctl is-active --quiet whisplay-daemon.service; then
    echo "Disabling the SPI Whisplay daemon which owns the panel pins"
    systemctl disable --now whisplay-daemon.service
fi
install -d /boot/overlay-user
for name in "${names[@]}"; do
    install -m 644 "$work/$name.dtbo" /boot/overlay-user/
    if ! grep -q '^user_overlays=' "$envfile"; then
        printf '\nuser_overlays=%s\n' "$name" >> "$envfile"
    elif ! grep -Eq "^user_overlays=(.*[[:space:]])?$name([[:space:]]|$)" "$envfile"; then
        sed -i "/^user_overlays=/ s/$/ $name/" "$envfile"
    fi
done
echo "Reboot to load Whisplay Plus."
