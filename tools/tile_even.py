"""Takes the broad light and dark patches out of a tiling picture, so a long wall
does not show the same blotch every few metres. Used by tools/install_pieces.py;
needs numpy (Blender's own Python has it).
"""
import struct
import zlib

import numpy as np

# How much of the broad light and dark a picture keeps, and how broad is broad
# (waves round the tile).
KEEPS = 0.25
WAVES = 5.0


def read_png(blob):
    """An 8-bit colour PNG as an array of rows, columns, channels."""
    at, body, head = 8, b"", None
    while at < len(blob):
        size, tag = struct.unpack(">I4s", blob[at:at + 8])
        if tag == b"IHDR":
            head = struct.unpack(">IIBBBBB", blob[at + 8:at + 21])
        elif tag == b"IDAT":
            body += blob[at + 8:at + 8 + size]
        at += 12 + size
    w, h, depth, colour, _, _, laced = head
    n = {2: 3, 6: 4}.get(colour)
    if depth != 8 or n is None or laced:
        raise ValueError("only plain 8-bit colour PNGs")
    raw = np.frombuffer(zlib.decompress(body), np.uint8).reshape(h, w * n + 1)
    out = np.zeros((h, w, n), np.uint8)
    above = np.zeros((w, n), np.int32)
    for y in range(h):
        kind, line = raw[y, 0], raw[y, 1:].reshape(w, n).astype(np.int32)
        if kind == 1:
            line = np.cumsum(line, axis=0)
        elif kind == 2:
            line = line + above
        elif kind in (3, 4):
            up = above.tolist()
            left, corner, done = [0] * n, [0] * n, []
            for x, px in enumerate(line.tolist()):
                now = []
                for c in range(n):
                    a, b, d = left[c], up[x][c], corner[c]
                    if kind == 3:
                        guess = (a + b) // 2
                    else:
                        pa, pb, pc = abs(b - d), abs(a - d), abs(a + b - 2 * d)
                        guess = a if pa <= pb and pa <= pc else b if pb <= pc else d
                    now.append((px[c] + guess) & 255)
                left, corner = now, up[x]
                done.append(now)
            line = np.array(done, np.int32)
        above = line & 255
        out[y] = above
    return out


def write_png(img):
    h, w, n = img.shape
    raw = np.zeros((h, w * n + 1), np.uint8)
    raw[:, 0] = 2
    flat = img.reshape(h, w * n).astype(np.int32)
    raw[:, 1:] = (flat - np.vstack([np.zeros((1, w * n), np.int32), flat[:-1]])) & 255

    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {3: 2, 4: 6}[n], 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw.tobytes(), 9)) + chunk(b"IEND", b""))


def evened(blob):
    img = read_png(blob)
    light = img[..., :3].astype(np.float64).mean(axis=2) + 1.0
    # The transform wraps round as the tile does, so the edges still meet.
    fy = np.fft.fftfreq(light.shape[0]) * light.shape[0]
    fx = np.fft.fftfreq(light.shape[1]) * light.shape[1]
    keep = np.exp(-(fy[:, None] ** 2 + fx[None, :] ** 2) / (2.0 * WAVES ** 2))
    broad = np.real(np.fft.ifft2(np.fft.fft2(light) * keep))
    lift = (broad.mean() / broad) ** (1.0 - KEEPS)
    out = img.copy()
    out[..., :3] = np.clip(img[..., :3] * lift[..., None] + 0.5, 0, 255)
    return write_png(out)
