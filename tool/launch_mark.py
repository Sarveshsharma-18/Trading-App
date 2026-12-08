"""Regenerates the iOS launch mark.

    python3 tool/launch_mark.py ios/Runner/Assets.xcassets/LaunchImage.imageset

Shapes are sampled on a 4x4 grid per pixel, which anti-aliases the diagonal
arrow head as evenly as the round stroke caps. Written without an imaging
library so the art can be regenerated from a clean checkout with nothing
installed.

The Android side draws the same geometry as a vector at
android/app/src/main/res/drawable/launch_mark.xml - keep the two in step.
"""
import struct, zlib, math, sys

UP = (0x00, 0xC8, 0x53)      # the app's gain green
BOX = 168.0
SS = 4                        # samples per axis

# A rising chart with one pullback, drawn in a 168x168 design box. The last
# knot is the arrow tip; the stroke itself stops at the head's base so a round
# cap cannot poke out past the point.
KNOTS = [(24, 124), (62, 84), (90, 104), (132, 42)]
STROKE_W = 14.0
HEAD_LEN, HEAD_HALF = 34.0, 20.0


def _head_and_stroke():
    (ax, ay), tip = KNOTS[-2], KNOTS[-1]
    ux, uy = tip[0] - ax, tip[1] - ay
    n = math.hypot(ux, uy)
    ux, uy = ux / n, uy / n
    base = (tip[0] - ux * HEAD_LEN, tip[1] - uy * HEAD_LEN)
    px, py = -uy, ux
    head = (tip,
            (base[0] + px * HEAD_HALF, base[1] + py * HEAD_HALF),
            (base[0] - px * HEAD_HALF, base[1] - py * HEAD_HALF))
    # Overlap the base slightly so the join is seamless.
    stroke = KNOTS[:-1] + [(base[0] + ux * 4, base[1] + uy * 4)]
    return head, stroke


HEAD, STROKE = _head_and_stroke()


def seg_distance(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    L2 = vx * vx + vy * vy
    t = 0.0 if L2 == 0 else max(0.0, min(1.0, (wx * vx + wy * vy) / L2))
    return math.hypot(ax + t * vx - px, ay + t * vy - py)


def in_triangle(px, py, tri):
    (x1, y1), (x2, y2), (x3, y3) = tri
    d = (y2 - y3) * (x1 - x3) + (x3 - x2) * (y1 - y3)
    if d == 0:
        return False
    a = ((y2 - y3) * (px - x3) + (x3 - x2) * (py - y3)) / d
    b = ((y3 - y1) * (px - x3) + (x1 - x3) * (py - y3)) / d
    return a >= 0 and b >= 0 and (1 - a - b) >= 0


def covered(px, py):
    half = STROKE_W / 2
    for i in range(len(STROKE) - 1):
        if seg_distance(px, py, *STROKE[i], *STROKE[i + 1]) <= half:
            return True
    return in_triangle(px, py, HEAD)


def render(size, path):
    scale = size / BOX
    step = 1.0 / (SS * scale)
    start = step / 2
    rows = []
    for y in range(size):
        row = bytearray([0])          # PNG filter byte: none
        y0 = y / scale
        for x in range(size):
            x0 = x / scale
            hits = 0
            for sy in range(SS):
                py = y0 + start + sy * step
                for sx in range(SS):
                    if covered(x0 + start + sx * step, py):
                        hits += 1
            row += bytes((*UP, (hits * 255) // (SS * SS)))
        rows.append(bytes(row))

    def chunk(tag, data):
        return (struct.pack('>I', len(data)) + tag + data
                + struct.pack('>I', zlib.crc32(tag + data) & 0xFFFFFFFF))

    png = (b'\x89PNG\r\n\x1a\n'
           + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
           + chunk(b'IDAT', zlib.compress(b''.join(rows), 9))
           + chunk(b'IEND', b''))
    open(path, 'wb').write(png)
    print('wrote', path, size)


out = sys.argv[1]
for factor, name in ((1, 'LaunchImage.png'), (2, 'LaunchImage@2x.png'), (3, 'LaunchImage@3x.png')):
    render(int(BOX * factor), f'{out}/{name}')
