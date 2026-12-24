"""Exercise platform selection without a display, audio server or hardware."""

import sys
import unittest
from unittest.mock import Mock, patch

from demo.whisplay_hat_plus_demo import audio, zero3w_audio

with patch.dict(sys.modules, {"pygame": Mock(), "smbus2": Mock()}):
    from demo.whisplay_hat_plus_demo import main


class DemoAudioTest(unittest.TestCase):
    def check_route(self, release, source, direct):
        demo = main.HatPlusDemo.__new__(main.HatPlusDemo)
        demo.player = None
        with patch.object(main, "Path") as path, patch.object(main, "SMBus") as bus, \
             patch.object(main, "QMI8658B"), patch.object(main, "MQC5883P") as mag, \
             patch.object(main, "GpioHardware"), \
             patch.object(main, "LedClassGpioHardware"), \
             patch.object(audio, "find_device", side_effect=[source, ("speaker", "Whisplay Sound")]), \
             patch.object(audio, "set_100_percent", return_value=True) as volume:
            path.return_value.exists.return_value = False
            path.return_value.is_file.return_value = release is not None
            path.return_value.read_text.return_value = release
            demo.init_hardware()
            mag.assert_called_once_with(bus.return_value)
            if release is None:
                bus.assert_called_once_with(1)
                volume.assert_called_once_with(source[0], "speaker")
            self.assertEqual(demo.direct_mic, direct)
            with patch.object(audio, "record_with_peak") as pulse, \
                 patch.object(zero3w_audio, "record_mic") as alsa, \
                 patch.object(audio, "wav_peak", return_value=0.1), \
                 patch.object(main.subprocess, "Popen") as playback:
                demo._record_worker()
                playback.assert_called_once()
                if direct:
                    alsa.assert_called_once_with(4.0, demo.set_record_peak)
                    pulse.assert_not_called()
                else:
                    pulse.assert_called_once_with(source[0], 4.0, demo.set_record_peak)
                    alsa.assert_not_called()

    def test_raspberry_pi(self):
        self.check_route(None, ("alsa_input.usb", "USB"), False)

    def test_raspberry_pi_default_source(self):
        self.check_route(None, ("", "not found"), False)

    def test_other_orange_pi(self):
        self.check_route("BOARD=orangepizero3", ("", "not found"), False)

    def test_zero3w_no_mic(self):
        self.check_route("BOARD=orangepizero3w", ("", "not found"), True)

    def test_zero3w_pulse_mic(self):
        self.check_route("BOARD=orangepizero3w", ("mic", "Whisplay Sound"), False)
