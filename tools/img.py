"""Tiny pure-Python image helpers: write 32-bit TGA, and draw anti-aliased shapes from distance
functions. Most add-on textures are white with alpha so the add-on can tint them; write_tga_rgba writes coloured ones
(backgrounds.py's skies, stars.py's stars)."""
import math
import struct


def write_tga(path, alpha):
    """White TGA with the given alpha rows (0..1), for the game to tint."""
    write_tga_rgba(path, [[(1, 1, 1, a) for a in row] for row in alpha])


def render(inside, size=64, ss=4):
    """inside(x, y) -> bool in a 0..1 square; supersampled coverage."""
    out = [[0.0] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            hit = 0
            for sy in range(ss):
                for sx in range(ss):
                    if inside((x + (sx + 0.5) / ss) / size, (y + (sy + 0.5) / ss) / size):
                        hit += 1
            out[y][x] = hit / (ss * ss)
    return out


def seg_dist(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy)))
    return math.hypot(px - ax - vx * t, py - ay - vy * t)


def polyline(points, width):
    def inside(x, y):
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            if seg_dist(x, y, ax, ay, bx, by) <= width / 2:
                return True
        return False
    return inside


def write_tga_rgba(path, rows):
    """Colour TGA from rows of (r, g, b, a) floats 0..1, straight (not premultiplied) alpha. For art that is drawn in
    its own colours rather than tinted in game, such as the backgrounds."""
    h, w = len(rows), len(rows[0])
    # Bottom-up rows (descriptor 8), the same layout as the add-on's existing icons.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    body = bytearray()

    def byte(v):
        return max(0, min(255, int(round(v * 255))))
    for y in range(h - 1, -1, -1):
        for r, g, b, a in rows[y]:
            body += bytes((byte(b), byte(g), byte(r), byte(a)))
    open(path, "wb").write(header + bytes(body))
