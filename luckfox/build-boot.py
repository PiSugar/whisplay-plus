#!/usr/bin/env python3
"""Prepare the vendor 261020 Zero W microSD FIT, including rk-kernel.dtb."""
import argparse
import hashlib
from pathlib import Path
import struct
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
STOCK_SHA256 = "513c35e6c04aed9c24b222a4d9dc335f342dc42880ae6df0f75d2ee392675dd8"
BLOCK = 512


def padded(data):
    return data + bytes(-len(data) % BLOCK)


def resource_with_dtb(resource, dtb):
    count = struct.unpack_from("<I", resource, 12)[0]
    output = bytearray(resource[:BLOCK * (count + 1)])
    for i in range(count):
        entry = BLOCK * (i + 1)
        name = resource[entry + 4:entry + 224].split(b"\0", 1)[0]
        hash_size, sector, size = struct.unpack_from("<III", resource, entry + 256)
        data = resource[sector * BLOCK:sector * BLOCK + size]
        if name == b"rk-kernel.dtb":
            data = dtb
        if hash_size != 20:
            raise ValueError("Unexpected Rockchip resource hash format")
        output[entry + 224:entry + 244] = hashlib.sha1(data).digest()
        struct.pack_into("<II", output, entry + 260, len(output) // BLOCK, len(data))
        output.extend(padded(data))
    return output


def build(stock, work):
    if hashlib.sha256(stock).hexdigest() != STOCK_SHA256:
        raise ValueError("Expected boot.img from Luckfox_Lyra_Zero_W_MicroSD_261020")
    header = work / "header.dtb"
    header.write_bytes(stock[:int.from_bytes(stock[4:8], "big")])

    def get(node, key):
        return int(subprocess.check_output(["fdtget", "-tu", header, node, key]))

    def put(node, key, typ, *values):
        subprocess.run(["fdtput", "-t", typ, header, node, key, *map(str, values)], check=True)

    images = {}
    trailer = b""
    for name in ("fdt", "kernel", "resource"):
        node = "/images/" + name
        pos = get(node, "data-position")
        size = get(node, "data-size")
        images[name] = stock[pos:pos + size]
        if name == "resource":
            trailer = stock[pos + len(padded(images[name])):]
    base, merged = work / "vendor.dtb", work / "plus.dtb"
    base.write_bytes(images["fdt"])
    subprocess.run([HERE / "build-hat-dtb.sh", base, merged], check=True)
    images["fdt"] = merged.read_bytes()
    images["resource"] = resource_with_dtb(images["resource"], images["fdt"])

    output = bytearray(get("/images/fdt", "data-position"))
    for name, payload in images.items():
        node = "/images/" + name
        put(node, "data-position", "u", len(output))
        put(node, "data-size", "u", len(payload))
        put(node + "/hash", "value", "bx", *(format(b, "02x") for b in hashlib.sha256(payload).digest()))
        output.extend(padded(payload))
    # Preserve vendor trailing alignment/padding.
    output.extend(trailer)
    put("/", "totalsize", "u", len(output))
    output[:header.stat().st_size] = header.read_bytes()
    return output


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        data = build(args.stock.read_bytes(), Path(tmp))
    with args.output.open("xb") as target:
        target.write(data)
