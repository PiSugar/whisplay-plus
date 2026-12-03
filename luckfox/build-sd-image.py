#!/usr/bin/env python3
"""Build a ready-to-flash HAT+ image from the original 261020 microSD release."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
STOCK_SHA = "8e759623a0145630b5cd1f3ca6673fdced462eeacd0e32977abcbd2fa711d77a"
# GPT geometry in the pinned, unmodified 261020 sd_update.img
BOOT = 16384 * 512
ROOT = 65536 * 512
ROOT_SIZE = (510608 - 65536) * 512


def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            result.update(block)
    return result.digest()


def build(source, output):
    if not source.is_file() or digest(source).hex() != STOCK_SHA:
        raise ValueError("Input must be the original Lyra Zero W 261020 sd_update.img")
    if output.exists():
        raise FileExistsError(output)
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        work = Path(tmp)
        root = work / "rootfs"
        with source.open("rb") as f:
            f.seek(BOOT)
            (work / "boot.img").write_bytes(f.read(8109568))
            f.seek(ROOT)
            root.write_bytes(f.read(ROOT_SIZE))
        subprocess.run([HERE / "build-boot.py", work / "boot.img", work / "hat.img"], check=True)
        files = {
            "/lib/modules/6.1.99/extra/snd-soc-whisplay-plus.ko": HERE / "modules/6.1.99/snd-soc-whisplay-plus.ko",
            "/etc/init.d/S35whisplay-plus": HERE / "S35whisplay-plus",
            "/etc/asound.conf": HERE / "asound.conf",
            "/usr/bin/whisplay-hardware": HERE / "whisplay-hardware",
            "/usr/share/whisplay-plus/whisplay_sensors.py": HERE.parent / "sensors/whisplay_sensors.py",
        }
        commands = ["mkdir /lib/modules/6.1.99/extra", "mkdir /usr/share/whisplay-plus"]
        for i, (dest, src) in enumerate(files.items()):
            shutil.copyfile(src, work / f"src{i}")
            mode = "0100755" if os.access(src, os.X_OK) else "0100644"
            commands.extend([f"write src{i} {dest}", f"set_inode_field {dest} mode {mode}",
                             f"dump {dest} check{i}"])
        subprocess.run(["debugfs", "-w", "-f", "-", root], input="\n".join(commands)+"\n",
                       text=True, cwd=work, check=True)
        for i, src in enumerate(files.values()):
            if digest(src) != digest(work / f"check{i}"):
                raise ValueError(f"Installed content mismatch for {src}")
        subprocess.run(["e2fsck", "-fn", root], check=True)
        image = work / "result.img"
        shutil.copyfile(source, image)
        with image.open("r+b") as f:
            f.seek(BOOT)
            f.write((work / "hat.img").read_bytes())
            f.seek(ROOT)
            with root.open("rb") as r:
                shutil.copyfileobj(r, f)
        os.link(image, output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock_sd_update", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.stock_sd_update, args.output.resolve())
