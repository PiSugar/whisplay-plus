#!/bin/sh
set -eu
if [ "$#" -ne 2 ] || [ -e "$2" ]; then
    echo "Usage: $0 vendor.dtb new-hat.dtb" >&2
    exit 1
fi
here=$(dirname "$0")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
base=$work/display.dtb
"$here/build-panel-dtb.sh" "$1" "$base"
if ! fdtget -p "$base" /__symbols__ >/dev/null 2>&1; then fdtput -c "$base" /__symbols__; fi
symbol() {
    fdtget -tu "$base" "$2" phandle >/dev/null
    fdtput -ts "$base" /__symbols__ "$1" "$2"
}
symbol gpio0 /pinctrl/gpio@ff940000
symbol cru /clock-controller@ff9a0000
symbol dmac1 /dma-controller@ff008000
symbol bias_none /pinctrl/pcfg-pull-none
symbol bias_up /pinctrl/pcfg-pull-up
symbol bias_down /pinctrl/pcfg-pull-down
dtc -@ -Wno-interrupts_property -I dts -O dtb -o "$work/io.dtbo" "$here/hat-plus-io.dts"
fdtoverlay -i "$base" -o "$work/hat.dtb" "$work/io.dtbo"
cp "$work/hat.dtb" "$2"
