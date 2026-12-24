"""Direct ES8389 capture for Orange Pi Zero 3W images without a PulseAudio mic."""

import subprocess
import time
from pathlib import Path

from . import audio


def record_mic(seconds: float, on_peak) -> Path:
    path = audio.RECORDING
    path.unlink(missing_ok=True)
    cmd = [
        "arecord", "-q", "-D", "plughw:whisplaysound,0", "-t", "wav",
        "-f", "S16_LE", "-r", str(audio.RATE), "-c", "2",
        "--samples", str(round(seconds * audio.RATE)), str(path),
    ]
    with subprocess.Popen(cmd) as proc:
        deadline = time.monotonic() + seconds + 2
        try:
            while proc.poll() is None:
                if time.monotonic() >= deadline:
                    raise RuntimeError("Whisplay mic timed out")
                on_peak(audio.raw_file_peak(path))
                time.sleep(0.08)
        finally:
            if proc.poll() is None:
                proc.kill()
        if proc.returncode:
            raise RuntimeError("Whisplay mic unavailable or busy")
    if not path.exists() or path.stat().st_size <= 44:
        raise RuntimeError("No microphone data")
    on_peak(audio.raw_file_peak(path))
    return path
