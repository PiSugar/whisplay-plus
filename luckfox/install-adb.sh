#!/bin/sh
# Build with host dtc tools and install on one explicitly selected USB device.
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo "Usage: $0 ADB_SERIAL vendor-boot.img [--replace-boot]" >&2
    exit 1
fi
serial=$1
mode=stock
case "${3:-}" in --replace-boot) mode=replace ;; '') ;; *) exit 2 ;; esac
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
remote=$(adb -s "$serial" shell mktemp -d /tmp/whisplay-plus.XXXXXX | tr -d '\r')
case "$remote" in /tmp/whisplay-plus.??????) ;; *) exit 1 ;; esac
trap 'rm -rf "$work"; adb -s "$serial" shell rm -rf "$remote" >/dev/null' EXIT
python3 "$here/build-boot.py" "$2" "$work/boot.img"
cp "$here"/modules/6.1.99/*.ko "$here"/S35whisplay-plus "$here"/asound.conf "$here"/whisplay-hardware "$here"/install-board.sh "$here"/../sensors/whisplay_sensors.py "$work/"
(cd "$work"; if command -v sha256sum >/dev/null; then sha256sum *; else shasum -a 256 *; fi) > "$work.sums"
mv "$work.sums" "$work/SHA256SUMS"
adb -s "$serial" push "$work/." "$remote/"
adb -s "$serial" shell sh "$remote/install-board.sh" "$mode"
