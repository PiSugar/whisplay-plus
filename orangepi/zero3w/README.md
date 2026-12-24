# Whisplay Plus on Orange Pi Zero 3W

Experimental port for the official Debian Bookworm image with kernel
`6.6.98-sun60iw2`. The three overlays compile and merge with the
[Orange Pi 6.6 board tree](https://github.com/orangepi-xunlong/linux-orangepi/blob/orange-pi-6.6-sun60iw2/arch/arm64/boot/dts/allwinner/sun60i-a733-orangepi-zero3w.dts).
On the test board, continuous-clock non-burst mode produced 480×640 at
70.3 Hz with an advancing vblank counter. Burst mode produced repeated
rows and half-screen corruption. GT911 reported ID 911, firmware 1060,
and input ranges 0–479 and 0–639. PD3 needs a pull-up for falling-edge
interrupts. Without it the chip can enumerate but report no touches. The button registered as BTN_0.
Both ES8389 PCM directions enumerated. IMU samples were read on bus 0.
The production MQC5883P still needs verification on a production board.

## Wiring assumptions

Power off first. Verify the DSI adapter pinout, supply voltage, polarity
and cable orientation before connecting. The overlay assumes DSI1 clock
and lanes 0/1 plus TWI12 on the display cable. A matching connector alone
does not establish compatibility.

| Function | Orange Pi connection |
| --- | --- |
| ST7701P | BSP DSI1 virtual panel, 480×640 RGB888, two lanes |
| Panel reset and backlight | Header 7 (PB4) and 15 (PE11), on/off only |
| GT911 | TWI12 at 0x5d, reset 31 (PE13), IRQ 33 (PD3, internal pull-up) |
| ES8389, QMI8658B, MQC5883P | TWI0 on 3/5, addresses 0x10, 0x6b, 0x2c |
| I2S0 | BCLK 12, LRCK 35, DIN 38, DOUT 40 |
| Red, green, blue | 22 (PD0), 18 (PL3), 16 (PL2), active low |
| Button and Grove selector | 11 (PB0) active high, 13 (PB1) defaults low for I²C |

The BSP panel driver uses the ST7701P vendor command sequence from
`display/driver/st7701p_pisugar.c`. Do not enable the stock LCD overlay,
UART2, UART7 or PWM0 channel 3 alongside this setup. Check other overlays
for pin conflicts. The installer builds the missing gpio-keys module on the stock kernel
using the matching headers and checksum-verified Orange Pi source.
For offline builds set GPIO_KEYS_SOURCE to the absolute path to gpio_keys.c.

## Installation

Use the A733 audio driver in the sibling PiSugar/Whisplay repository.
Only its sound installer is used. The full Whisplay installer enables SPI
for a different screen. From the whisplay-plus root on the board, run

```sh
git clone https://github.com/PiSugar/Whisplay.git ../Whisplay
git -C ../Whisplay checkout 7b78285cc195ab9149f941b69067cb72014b20f6
sudo apt-get install device-tree-compiler python3-smbus alsa-utils wget xz-utils
./orangepi/zero3w/install.sh --check /boot/dtb/allwinner/sun60i-a733-orangepi-zero3w.dtb
sudo ./orangepi/zero3w/install.sh
sudo reboot
```

Skip the clone and checkout for an existing compatible checkout. For a
different location set `WHISPLAY_SOUNDCARD_DIR` to the absolute path of
`audio/whisplay-soundcard`. The check only applies the three overlays to
the supplied base DTB. The installer backs up orangepiEnv.txt, runs the
sound installer unless the A733 overlay and sound card are already active,
disables the older SPI whisplay-daemon service if present, and enables both
Plus overlays. The sound installer provides kernel headers, modules and
ALSA configuration. Rebuild modules after a kernel change.

## Verification and recovery

```sh
cat /sys/class/drm/*DSI*/modes
grep -Ei 'goodix|whisplay' /proc/bus/input/devices
ls /sys/class/leds/whisplay*
aplay -l
arecord -l
sudo python3 sensors/whisplay_sensors.py --bus 0
```

Check for 480x640, test all four touch corners and press the button.
The sensor command prints 12 samples. Calibrate heading before use.
To revert the boot configuration,
restore the printed backup over /boot/orangepiEnv.txt and reboot.
If necessary, mount the boot partition on another computer. This disables
the newly added overlays but leaves installed packages and audio files in place.
If returning to the SPI HAT, run `sudo systemctl enable --now whisplay-daemon`
after restoring the previous boot configuration and restarting.
