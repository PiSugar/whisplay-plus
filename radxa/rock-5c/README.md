# Whisplay Plus on Radxa ROCK 5C

This port targets the Radxa Debian 12 vendor kernel `6.1.43-15-rk2312`. Connect the HAT to the 40-pin header and the display through a ROCK 5C 39-pin to Raspberry Pi 15-pin **DSI** adapter. The ribbon carries two DSI lanes and touch I²C. The HAT uses header pins 7 and 15 for display reset and backlight, and pins 31 and 33 for touch reset and IRQ.

From the repository root, with matching kernel headers, a C compiler, make, curl and device-tree-compiler installed, run:

```sh
sudo ./radxa/rock-5c/install.sh
sudo reboot
```

The installer builds the ST7701P driver against the running kernel. When the kernel omits mainline Goodix support, it also builds the Linux v6.1.43 GT911 driver. The source files are checksum-verified. For an offline build, pass `sudo GOODIX_SOURCE_DIR=/absolute/path/to/sources ./radxa/rock-5c/install.sh` with the three files listed in `goodix.sha256`. Rebuild after a kernel upgrade.

| Function | ROCK 5C interface |
| --- | --- |
| Display | DSI0, VP3, two lanes, RGB888, 480×640 |
| Brightness | PWM11 M1 on header pin 15, levels 0–9 in `/sys/class/backlight/whisplay-backlight/brightness` |
| Touch | I²C5 M2, GT911 at 0x5d, Linux multitouch input. On the official KDE X11 desktop, the cursor starts hidden, hides on touch and reappears when the mouse moves. |
| IMU and compass | I²C8 M2 on pins 3/5, addresses 0x6b and 0x2c |
| RGB | Active-low pins 22/18/16, LED class devices `whisplay:red`, `whisplay:green`, `whisplay:blue` |
| Button | Pin 11, `/dev/input/by-path/platform-whisplay-button-event`, BTN_0 |
| Grove Port.X | Pin 13 defaults low for I²C8. UART on pins 8/10 shares the default debug console. |

The backlight defaults to level 9 (full brightness). The PWM table is nonlinear: level 3 is about 3.5% duty and level 8 is about 75%. The official image can restore a saved level at boot. Use the KDE brightness slider to change the current level.

To sample the IMU and magnetometer, install Debian's `python3-smbus` package and run:

```sh
python3 sensors/whisplay_sensors.py --bus 8
```

## Audio wiring

The ES8389 control interface is on I²C8 at 0x10. With a straight-through header, BCLK (12), capture data (38) and playback data (40) align. The HAT expects LRCK on pin 35. ROCK 5C routes I2S1 LRCK to pin 36 and I2S1 MCLK to pin 35.

### Modify a 40-pin stacking header

The modified header carries **ROCK 5C physical pin 36 (LRCK) to HAT+ physical pin 35**. Disconnect power and remove the stacking header from both boards before working on it.

1. Locate pins 35 and 36. They form the third pair counting from the pin 39/40 end. Pull both metal contacts straight out of the stacking header.
2. Pull one longer contact from a spare header and insert it into position **36**. Leave position **35** empty at the ROCK 5C end.
3. Bend the exposed upper part of the longer pin across one row toward **35**, then bend the tip upright so it enters the HAT+ pin 35 socket parallel to its neighbours. The base stays in position 36.

![Pin locator and three assembly steps showing the longer pin offset from ROCK 5C pin 36 to HAT+ pin 35.](images/header-lrck-mod.svg)

| Modified header | Header on the ROCK 5C, before seating the HAT+ |
| --- | --- |
| ![Close-up of the longer contact bent across one row.](images/header-bent-pin.webp) | ![The offset tip aligned under the HAT+ socket.](images/header-on-rock-5c.webp) |

Before fitting the header, use a continuity meter to check the path from the ROCK-side 36 contact to the HAT-side 35 tip. Check that the bent section clears adjacent pins and that ROCK-side 35 is isolated.

Install with `sudo ./radxa/rock-5c/install.sh --audio` and reboot. Keep the `--audio` option on subsequent installs with this wiring. On the official kernel, simultaneous playback and stereo capture were verified at 48 kHz, S16_LE on `hw:whisplaysound,0` by recording two successive speaker tones on both microphone channels.

### Recording sample rate and playback clicks

Use **48 kHz** when recording from Whisplay Sound on the ROCK 5C desktop. On the tested Radxa image, PipeWire ran the capture device at 48 kHz while `parecord` defaulted to 44.1 kHz. With that default, the demo's **Record** button produced a WAV file with sharp transients roughly every 43 ms, audible as repeated clicks during automatic playback.

On ROCK 5C the demo passes `--rate=48000 --format=s16le --channels=2 --latency-msec=50` to `parecord`. With these settings, the periodic spikes disappeared from both the captured WAV and the playback monitor signal in the same test. The demo selects these options only on ROCK 5C. Raspberry Pi continues to use its existing recording defaults.

## Rollback

The installer installs `unclutter-xfixes` if needed and enables it for KDE logins via `/etc/xdg/autostart/whisplay-touch-cursor.desktop`. For offline installation, install the package in advance. To undo the cursor setting, remove that autostart file and log in again. If you also configured it manually for your account, remove the same entry under `~/.config/autostart/`.

Rename the installed `/boot/dtbo/whisplay-plus-*.dtbo` files to end in `.dtbo.disabled`, run `sudo u-boot-update` and reboot. The recovery entry generated by this image also omits the overlays.

[Radxa ROCK 5C hardware interface](https://docs.radxa.com/rock5/rock5c/hardware-design/hardware-interface)
