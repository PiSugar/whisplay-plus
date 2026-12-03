#!/bin/sh
# Build a replacement FDT for the Lyra Zero W BSP boot FIT.
set -eu
if [ "$#" -ne 2 ] || [ -e "$2" ]; then
    echo "Usage: $0 vendor.dtb new-panel.dtb (output must be new)" >&2
    exit 1
fi
base=$1
if [ "$(fdtget -t s "$base" / model)" != "Luckfox Lyra Zero W" ]; then
    echo "Expected a Luckfox Lyra Zero W DTB" >&2
    exit 1
fi
panel=/dsi@ff640000/panel@0
[ "$(fdtget -t s "$base" "$panel" compatible)" = simple-panel-dsi ]
bank=/pinctrl/gpio@ff940000
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
dtc -@ -I dts -O dtb -o "$work/panel.dtbo" "$(dirname "$0")/lyra-zero-w-panel.dts"
fdtoverlay -i "$base" -o "$work/panel.dtb" "$work/panel.dtbo"
# Physical pin 7, GPIO0_A2, active low. Stock DTBs lack __symbols__.
if ! gpio=$(fdtget -t u "$work/panel.dtb" "$bank" phandle 2>/dev/null); then
    # The vendor boot FDT can omit the handle on an unreferenced GPIO bank.
    dtc -q -q -q -I dtb -O dts "$work/panel.dtb" > "$work/tree.dts"
    handles=$(sed -nE 's/^[[:space:]]*(linux,)?phandle = <(0x[0-9a-f]+)>;.*/\2/p' "$work/tree.dts" )
    gpio=1
    for handle in $handles; do
        if [ "$((handle))" -ge "$gpio" ]; then gpio=$((handle + 1)); fi
    done
    fdtput -t u "$work/panel.dtb" "$bank" phandle "$gpio"
fi
fdtput -t u "$work/panel.dtb" "$panel" reset-gpios "$gpio" 2 1
# Physical pins 31 (reset) and 33 (interrupt) on the 40-pin header.
touch=/i2c@ff050000/touchscreen@5d
gpio1=$(fdtget -t u "$work/panel.dtb" /pinctrl/gpio@ff870000 phandle)
pull=$(fdtget -t u "$base" /pinctrl/pcfg-pull-up phandle)
fdtput -t u "$work/panel.dtb" /pinctrl/whisplay-plus/i2c1-pins rockchip,pins 0 0 33 "$pull" 0 1 32 "$pull"
fdtput -t u "$work/panel.dtb" /pinctrl/whisplay-plus/touch-pins rockchip,pins 1 11 0 "$pull" 1 18 0 "$pull"
fdtput -t u "$work/panel.dtb" "$touch" interrupts 18 2
fdtput -t u "$work/panel.dtb" "$touch" interrupt-parent "$gpio1"
fdtput -t u "$work/panel.dtb" "$touch" irq-gpios "$gpio1" 18 0
fdtput -t u "$work/panel.dtb" "$touch" reset-gpios "$gpio1" 11 0
# Keep symbol-less vendor FDTs within their original FIT slot.
if ! fdtget -p "$base" /__symbols__ >/dev/null 2>&1; then
    fdtput -r "$work/panel.dtb" /__symbols__
fi
cp "$work/panel.dtb" "$2"
