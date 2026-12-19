# Whisplay Hat+ Driver for Raspberry Pi 3B/4B/5

<img src="https://docs.pisugar.com/img/whisplay_logo@4x-8.png" alt="Whisplay AI Chatbot" width="200" />

> ESP32-P4 work is tracked in [`esp32p4/`](esp32p4/README.md) and Luckfox Lyra Zero W work in [`luckfox/`](luckfox/README.md).
> Radxa ROCK 5C installation and wiring are documented in [radxa/rock-5c/](radxa/rock-5c/README.md).
> The Linux driver and installer below target Raspberry Pi.

Whisplay Hat+ driver project for Raspberry Pi OS Desktop on Raspberry Pi 3B/3B+, 4B and 5 (including CM5). It bundles the existing 2.8 inch MIPI-DSI display/touch driver with the Whisplay Sound card driver and a desktop demo that verifies display, touch, speaker, microphone, RGB LED, button, QMI8658B IMU and MQC5883P magnetometer.

## Hardware

| Function | Part / Interface |
| --- | --- |
| Display | ST7701P, 480x640, MIPI-DSI 2-lane, RGB888 |
| Touch | GT911, DSI connector I2C, address `0x5d` |
| Sound | Whisplay Sound with ES8389 (`0x10`), I2S audio and I2C1 control |
| IMU | QMI8658B, I2C1 address `0x6b`, expected ID `0x05` |
| Magnetometer | MQC5883P, I2C1 address `0x2c`, expected ID `0x80` |
| RGB LED | Same physical pins as Whisplay runtime: BOARD `22/18/16` |
| Button | Same physical pin as Whisplay runtime: BOARD `11`, pressed = high |
| Grove Port.X | I2C / UART, selected by BOARD `13` (GPIO27): low = I2C, high = UART |

Sensor coordinate frames:

- Screen coordinate frame uses the 480x640 screen as reference. With the screen facing the user, the lower-left corner is the origin, `X+` points right, `Y+` points up, and `Z+` points out of the screen.
- MQC5883P magnetometer raw axes point to screen `Y-`, `X+`, and `Z+`. Convert raw magnetic readings to screen coordinates as `screen_x = raw_y`, `screen_y = -raw_x`, `screen_z = raw_z`.
- QMI8658B gyroscope raw axes point to screen `X+`, `Y-`, and `Z-`. Convert raw gyro readings to screen coordinates as `screen_x = raw_x`, `screen_y = -raw_y`, `screen_z = -raw_z`.
- `demo/whisplay_hat_plus_demo/default_gyro_calibration.json` contains neutral MQC5883P defaults for calibration version `9`; each unit should be calibrated after installation.

Display/touch GPIO mapping:

| Function | GPIO |
| --- | --- |
| Panel reset | GPIO4, active low |
| Backlight enable | GPIO22, active high by default |
| Touch reset | GPIO6 |
| Touch IRQ | GPIO13, falling edge |
| Grove Port.X mode select | GPIO27 (BOARD pin 13): low = I2C, high = UART |

## Layout

```text
display/driver/                 ST7701P DRM panel kernel module
display/dts/display.dtsi         ST7701P + GT911 overlay fragments
overlay/whisplay-plus.dts        Aggregate overlay, includes display/sound/sensors
sound/                          Whisplay Sound kernel module
sound/dts/sound.dtsi             Whisplay Sound overlay fragments
sensors/sensors.dtsi             QMI8658B/MQC5883P overlay fragments
sensors/whisplay_sensors.py     User-space QMI8658B/MQC5883P sensor helper
demo/                           Raspberry Pi OS Desktop hardware demo
demo/whisplay_hat_plus_demo/gyro_map.py  Reusable gyro/compass simulated map
demo/test_apps/                 Standalone touch, sound and GYRO test apps
install.sh                      One-shot installer
uninstall.sh                    Uninstaller
```

## Install

Run on Raspberry Pi OS Desktop:

```bash
git clone https://github.com/PiSugar/whisplay-plus.git ~/whisplay-plus
cd ~/whisplay-plus
sudo bash install.sh
sudo reboot
```

The installer automatically detects the Raspberry Pi model. Pi 3B/3B+ and Pi
4B use their physical DSI1 connector (`display_dsi=1`); Pi 5/CM5 keeps the
existing DSI0 default.

The installer:

- installs build/runtime dependencies;
- builds `st7701p_pisugar.ko`;
- builds `snd-soc-whisplay-soundcard.ko`;
- builds and installs the aggregate `whisplay-plus.dtbo`;
- enables `i2c_arm`, `i2s` and `spi`;
- on Pi 3B/3B+ and Pi 4B, explicitly enables the DSI1 control bus with
  `dtparam=i2c_csi_dsi=on` and sets `camera_auto_detect=0`, preventing camera
  auto-detection from blocking the GT911 touch controller;
- adds the model-appropriate `dtoverlay=whisplay-plus` line to the boot
  `config.txt` (`display_dsi=1` is added automatically on Pi 3/4);
- disables Labwc mouse emulation for the GT911 so browser test apps receive
  independent multi-touch contacts;
- installs the desktop demo to `/opt/whisplay-hat-plus`.

`whisplay-plus` defaults to DSI0 internally. The installer automatically adds
`display_dsi=1` on Pi 3B/3B+ and Pi 4B because their physical display connector
uses DSI1. If a HAT EEPROM auto-loads `whisplay-plus.dtbo` on one of those
models, add this near the top of the boot `config.txt`, before any other
`dtoverlay=` line:

```ini
dtparam=display_dsi=1
```

Do not add an empty `dtoverlay=` line for this use case; that disables
automatic HAT EEPROM overlay loading globally.

### Display backlight brightness

On a Raspberry Pi OS kernel with `pwm-gpio` and `pwm-backlight` support, add
`pwm_backlight` to your existing Whisplay Plus overlay line in
`/boot/firmware/config.txt`, retaining any other parameters. For example, on a
Pi 5:

```ini
dtoverlay=whisplay-plus,pwm_backlight
```

On a Pi 3 or 4, use `dtoverlay=whisplay-plus,display_dsi=1,pwm_backlight`.
After reboot, open **Preferences → Control Centre → Screens** on Raspberry Pi
OS Desktop. Right-click the Whisplay DSI display and choose **Brightness**.

From a terminal, write a value from 0 (off) through 100 (full brightness):

```bash
echo 50 | sudo tee /sys/class/backlight/whisplay-backlight/brightness
```

The backlight uses 500 Hz software PWM on GPIO22. Boards that require inverted
backlight polarity can also set `backlight_active_low` on the same overlay line.
Omit `pwm_backlight` to use the original GPIO on/off control.

### Grove Port.X mode

The overlay drives GPIO27 (BOARD pin 13) low (`0`) by default, selecting I2C on
Grove Port.X:

```ini
dtoverlay=whisplay-plus
```

Select UART by adding the `port_x_uart` parameter. This makes GPIO27 output a
physical high level (`1`):

```ini
dtoverlay=whisplay-plus,port_x_uart
```

If the HAT EEPROM loads the overlay automatically, select UART before the
overlay is loaded instead:

```ini
dtparam=port_x_uart=on
```

The selector only routes Port.X to UART; UART must also be enabled in
`/boot/firmware/config.txt` when it is used:

```ini
enable_uart=1
```

## Release Image

GitHub Actions builds the arm64 Raspberry Pi OS Desktop release image with
`pi-gen`. The image asset is named `whisplay-plus.img.xz` and includes:

- Whisplay Hat+ display and sound modules for every kernel shipped in the
  image;
- the `whisplay-plus.dtbo` overlay, with DSI1 selected automatically on Pi
  3/4 and DSI0 on Pi 5/CM5;
- the desktop demo and the touch, sound and gyro diagnostics;
- PiSugar Power Manager, Sugar Wi-Fi configuration, Node.js 20 and automatic
  root filesystem expansion on first boot.

Pushes to `main` and `develop` build and validate the image. `develop` updates
the `develop-latest` prerelease, while a `v*` tag creates a normal GitHub
Release. The workflow can also be run manually; manual and `main` builds keep
their assets as workflow artifacts instead of publishing a Release.

The repository version is tracked in [`VERSION`](VERSION). Update it in the
release commit and create an annotated tag in the form `vX.Y.Z` on that commit.
The release workflow checks that the tag matches the version file.

## Verify

After reboot:

```bash
dmesg | grep -Ei 'st7701|goodix'
aplay -l | grep -i whisplay
cat /proc/bus/input/devices | grep -A5 -i goodix
python3 /opt/whisplay-hat-plus/sensors/whisplay_sensors.py
```

Expected sensor IDs:

```text
QMI8658B addr=0x6b id=0x05
MQC5883P addr=0x2c id=0x80
```

## Desktop Demo

Launch from the Raspberry Pi OS application menu as **Whisplay Hat+ Demo**, or run:

```bash
/opt/whisplay-hat-plus/demo/run-whisplay-hat-plus-demo.sh
```

The demo is fullscreen and shows:

- display size and recent touch points;
- Whisplay Sound sink/source and mic peak;
- speaker tone test at 100%;
- microphone recording test at 100%;
- RGB LED cycle;
- button pressed/released state;
- QMI8658B acceleration, gyro and temperature;
- MQC5883P magnetic vector and heading.

The circular simulated map is implemented in `demo/whisplay_hat_plus_demo/gyro_map.py`. `GyroMap` owns the map position, linear-acceleration motion model, gravity tracking, heading rotation, touch handling and the complete 480x640 modal rendering. Pass screen-frame IMU samples as `(ax, ay, az, gx, gy, gz)` and a fused compass heading to `GyroMap.update()`; attitude-only changes are removed before acceleration is integrated into map movement.

Three standalone hardware diagnostics are installed with the demo:

```bash
/opt/whisplay-hat-plus/demo/test_apps/touch/run.sh
/opt/whisplay-hat-plus/demo/test_apps/sound/run_sound_test.sh
/opt/whisplay-hat-plus/demo/test_apps/gyro/run_gyro_test.sh
```

Their source, desktop entries, icons and runtime notes are kept under `demo/test_apps/`.

Use **Cal** to calibrate sensors:

1. hold the device still for about 2 seconds to capture gyro bias;
2. choose the known compass direction (N/E/S/W), press **Cal**, then keep the device facing that direction for a few seconds to capture the compass heading offset.

Press `Esc`, `q`, or the **Quit** button to exit.

## Notes

- MQC5883P uses address `0x2c` and chip ID `0x80` on this Whisplay Hat+ design. The main branch does not probe or support the former QMC6309 sensor.
- The magnetometer is sensitive to the onboard speaker, magnets, cables and nearby metal. A hard-iron/soft-iron calibration is still recommended for accurate heading.
- The demo uses user-space I2C for QMI8658B/MQC5883P so it can run without an IIO kernel driver.
- HAT EEPROM can name `whisplay-plus.dtbo`. Users can override the display port with `dtparam=display_dsi=1` while keeping EEPROM auto-loading enabled.
