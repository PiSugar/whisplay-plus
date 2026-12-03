#!/bin/sh
# Install on the board, or forward the same installation to one USB board.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
if [ "$#" -ne 0 ]; then
    echo "Usage: $0 (set ANDROID_SERIAL to select a USB board)" >&2
    exit 2
fi
if [ ! -r /proc/device-tree/model ] || [ "$(tr -d '\000' </proc/device-tree/model)" != "Luckfox Lyra Zero W" ]; then
    device() {
        if [ -n "${ANDROID_SERIAL:-}" ]; then adb -s "$ANDROID_SERIAL" "$@"; else adb -d "$@"; fi
    }
    model=$(device shell cat /proc/device-tree/model | tr -d '\000\r')
    [ "$model" = "Luckfox Lyra Zero W" ] || { echo "Connect a Luckfox Lyra Zero W over USB." >&2; exit 1; }
    remote=$(device shell mktemp -d /tmp/whisplay-plus.XXXXXX | tr -d '\r')
    case "$remote" in /tmp/whisplay-plus.??????) ;; *) exit 1 ;; esac
    trap 'device shell rm -rf "$remote" >/dev/null' EXIT
    device shell mkdir -p "$remote/luckfox" "$remote/sensors"
    device push "$here/." "$remote/luckfox/" >/dev/null
    device push "$here/../sensors/whisplay_sensors.py" "$remote/sensors/" >/dev/null
    device shell sh "$remote/luckfox/install.sh"
    exit
fi

[ "$(id -u)" = 0 ] || { echo "Run the installer as root on the board." >&2; exit 1; }
[ "$(uname -r)" = 6.1.99 ] || { echo "Expected the Buildroot 261020 kernel (6.1.99)." >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for source in /dev/block/by-name/boot /var/lib/whisplay-plus/backup/boot.img; do
    [ -r "$source" ] || continue
    head -c 8109568 "$source" > "$work/vendor.img"
    if echo "513c35e6c04aed9c24b222a4d9dc335f342dc42880ae6df0f75d2ee392675dd8  $work/vendor.img" | sha256sum -c - >/dev/null 2>&1; then
        break
    fi
    rm "$work/vendor.img"
done
if [ ! -f "$work/vendor.img" ]; then
    echo "Stock 261020 boot image unavailable on the board. Use install-adb.sh with the vendor boot.img for a customized installation." >&2
    exit 1
fi
python3 "$here/build-boot.py" "$work/vendor.img" "$work/boot.img"
cp "$here/modules/6.1.99/snd-soc-whisplay-plus.ko" "$here/S35whisplay-plus" "$here/asound.conf" "$here/whisplay-hardware" "$here/install-board.sh" "$here/../sensors/whisplay_sensors.py" "$work/"
cd "$work"
sha256sum boot.img *.ko S35whisplay-plus asound.conf whisplay-hardware install-board.sh whisplay_sensors.py > SHA256SUMS
sh ./install-board.sh
