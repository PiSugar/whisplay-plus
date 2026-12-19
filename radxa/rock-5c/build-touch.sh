#!/bin/bash
# Called from the installer with a private temporary build directory.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$1"
for file in goodix.c goodix.h goodix_fwupload.c; do
    if [[ -n ${GOODIX_SOURCE_DIR:-} ]]; then
        cp "$GOODIX_SOURCE_DIR/$file" .
    else
        curl -fsSLo "$file" "https://raw.githubusercontent.com/gregkh/linux/v6.1.43/drivers/input/touchscreen/$file"
    fi
done
sha256sum -c "$here/goodix.sha256"
# The BSP already registers its unrelated gt9xx driver under Goodix-TS.
sed -i 's/\.name = "Goodix-TS"/.name = "Whisplay-GT911"/' goodix.c
printf '%s\n' 'obj-m := whisplay-gt911.o' 'whisplay-gt911-y := goodix.o goodix_fwupload.o' > Makefile
make -C "/lib/modules/$(uname -r)/build" M="$PWD" modules
