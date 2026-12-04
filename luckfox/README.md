# Whisplay Hat+ on Luckfox Lyra Zero W

The supported board image is **Luckfox_Lyra_Zero_W_MicroSD_261020**
(Buildroot, ARMv7 Linux 6.1.99). [Luckfox image downloads](https://wiki.luckfox.com/Luckfox-Lyra/Download)

## Migrate from the SPI Whisplay HAT

If this card ran the original SPI HAT, exit the chatbot or other foreground
HAT app from the Whisplay menu. In a root shell on the Buildroot host, stop
the old service before installing the HAT+ drivers:

```sh
if [ -f /etc/init.d/S99whisplay-daemon ]; then
    sh /etc/init.d/S99whisplay-daemon stop
fi
```

If the old setup enabled SPI0 through `luckfox-config`, save a copy of
`/etc/luckfox-config.json`, then disable that SPI0 configuration in
`luckfox-config`. Its pin routing can conflict with HAT+ audio or Grove UART
at boot. Preserve settings for unrelated peripherals. Keep the chatbot's
`.env` and application data for the HAT+ setup.

Continue with the driver installation below. If the installer reports that
the stock boot image is unavailable because the SPI setup replaced the boot
FIT, use the matching **261020** vendor `boot.img` from the host after
reviewing the boot customizations that will be replaced:

```sh
./luckfox/install-adb.sh SERIAL /path/to/261020/boot.img --replace-boot
```

After either install path, reboot once. This clears the old in-memory audio
overlay and module. Verify that `/sys/module/snd_soc_whisplay_plus` exists
and that `cat /proc/asound/cards` lists `whisplaysound` before starting
the HAT+ chatbot.

## Install the drivers

Connect the running board over USB. From the repository root on a host with
ADB installed, run

```sh
./luckfox/install.sh
```

The same command works directly on the board as root if the repository is
already there. The installer reads the vendor boot image from the board,
builds the HAT+ device tree, and installs the sound module and hardware tools.
After it reports success, reboot the board to activate the drivers.

With multiple USB boards connected, set `ANDROID_SERIAL` to the target
serial. The original boot partition and existing ALSA configuration are
backed up under `/var/lib/whisplay-plus/backup`. The installer disables an
existing `S99whisplay-daemon` because the SPI HAT service claims HAT+ GPIOs
and loads a different audio driver.

## Hardware interfaces

| Function | Lyra interface | Verification |
| --- | --- | --- |
| ST7701P | DSI-1, two lanes, RGB888, 480×640. Pin 7 reset, pin 15 LEDC high at boot | Display mode and visible backlight |
| GT911 | I²C1 at 0x5d, physical pins 31/33 reset/IRQ, both pulled up | Linux multitouch events |
| ES8389 | I²C1 at 0x10, SAI1 on physical pins 12/35/38/40 | New module probed the codec. A 997 Hz speaker tone was audible and present on both microphone channels |
| QMI8658B and MQC5883P | I²C1 at 0x6b and 0x2c | Live acceleration, angular velocity, temperature and magnetic field readings |
| RGB LED | Active-low physical pins 22/18/16, red/green/blue | Visible color cycle |
| HAT+ button | Active-high physical pin 11, Linux input event BTN_0 | Physical press and release recorded |

On the board, use the installed commands to exercise the hardware

```sh
cat /sys/class/drm/card0-DSI-1/modes
cat /proc/asound/cards
amixer -c whisplaysound scontrols
whisplay-hardware sensors
whisplay-hardware rgb red
whisplay-hardware rgb off
whisplay-hardware button
```

The button monitor reports press and release until Ctrl-C. Each LED channel is
also available under `/sys/class/leds/whisplay:{red,green,blue}/brightness`.

### Switch Grove Port.X

Port.X defaults to I²C after boot. Select the interface on the board with

```sh
whisplay-hardware port uart   # UART1 on /dev/ttyS1
whisplay-hardware port i2c    # I²C1 on /dev/i2c-1
```

## Sound module source and rebuild

The self-contained source in `sound/` comes from PiSugar/Whisplay,
`audio/whisplay-soundcard/src`, revision
`b93b15739e8a6fbaad1961db8edd3cbf90c4976f`. It retains the upstream
GPL headers. The HAT+ module is built as `snd-soc-whisplay-plus.ko` and
loads from `/lib/modules/6.1.99/extra` via `S35whisplay-plus`. Its ES8389
codec, regulators, clock, SAI controller and pin mux are declared in
`hat-plus-io.dts`. An existing Whisplay installation is unnecessary.

To rebuild on Linux, use the configured and built kernel tree corresponding to
the target firmware, including its generated headers and Module.symvers, and
the matching ARM hard-float cross toolchain. From the repository root run

```sh
make -C "$KERNEL_BUILD" M="$PWD/luckfox/sound" ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- modules
arm-linux-gnueabihf-strip --strip-debug -o luckfox/modules/6.1.99/snd-soc-whisplay-plus.ko luckfox/sound/snd-soc-whisplay-plus.ko
```

The bundled module is for the tested 261020 kernel ABI. Other Buildroot or
kernel releases need their own DTB, module build and hardware validation.
