"""Doi khung hinh testbench (frame_*.txt, moi dong 1 pixel RRGGBB, 640x480)
thanh anh PNG de xem. Khong can thu vien ngoai.

    python tools/frame2png.py sim/frame_title.txt [sim/frame_play.txt ...]
"""
import struct
import sys
import zlib

W, H = 640, 480


def chunk(tag, data):
    c = struct.pack(">I", len(data)) + tag + data
    return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def convert(src):
    with open(src) as f:
        px = [bytes.fromhex(line.strip()) for line in f if line.strip()]
    if len(px) != W * H:
        raise SystemExit(f"{src}: {len(px)} pixels, expected {W * H}")
    raw = b"".join(b"\x00" + b"".join(px[y * W:(y + 1) * W]) for y in range(H))
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9))
           + chunk(b"IEND", b""))
    dst = src.rsplit(".", 1)[0] + ".png"
    with open(dst, "wb") as f:
        f.write(png)
    print(dst)


for name in sys.argv[1:]:
    convert(name)
