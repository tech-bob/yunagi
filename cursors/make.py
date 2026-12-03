#!/usr/bin/env python3
"""Yunagi's pointers: plain ones in the Windows way, drawn here as SVG on a 32 px grid,
rendered with rsvg-convert and packed as Xcursor themes, chosen in Appearance → Pointer:
Yunagi/ (white, black edge), Yunagi-Black/, Yunagi-Outline/ and Yunagi-Pixel/. Run it after a change
and commit the result: install copies Yunagi/ as it is, without building."""
import math
import os
import shutil
import struct
import subprocess
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
sizes = [24, 28, 32, 36, 42, 48, 64]
accent = "#22d3ee"

LINE = 'stroke="#000" stroke-width="1.25" stroke-linejoin="round"'
ARROW = "M3 2 V24 L8.4 18.8 L12.2 27.4 L15.8 25.8 L12.1 17.5 H19.4 Z"


def arrow():
    return f'<path d="{ARROW}" fill="#fff" {LINE}/>'


def ring(cx, cy, r, w, turn):
    """A spinner: a faint track and an accent arc, turned by turn (0–1)."""
    return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#fff" stroke-width="{w + 2}"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#000" stroke-opacity="0.35" stroke-width="{w}"/>'
            f'<g transform="rotate({turn * 360} {cx} {cy})">'
            f'<path d="M{cx} {cy - r} A{r} {r} 0 0 1 {cx + r} {cy}" fill="none" stroke="{accent}" '
            f'stroke-width="{w}" stroke-linecap="round"/></g>')


WIDE = "M5 16 L11 9.5 V14.75 H21 V9.5 L27 16 L21 22.5 V17.25 H11 V22.5 Z"


def double(rotate, d="M3 16 L9 10 V14 H23 V10 L29 16 L23 22 V18 H9 V22 Z"):
    body = f'<path d="{d}" fill="#fff" {LINE}/>'
    return f'<g transform="rotate({rotate} 16 16)">{body}</g>'


HAND = ("M11 4 a2 2 0 0 1 4 0 V12.5 a2 2 0 0 1 4 0 V13.5 a2 2 0 0 1 4 0 V15 a2 2 0 0 1 4 0 "
        "V21.5 c0 4.2 -3 7.5 -7.2 7.5 H17 c-2.6 0 -4.2 -1.2 -5.6 -3.2 L5.6 18.6 "
        "c-1.1 -1.5 0.6 -3.4 2.3 -2.4 L11 18.4 Z")
FIST = ("M8 15 V12 a2 2 0 0 1 4 0 a2 2 0 0 1 4 0 a2 2 0 0 1 4 0 a2 2 0 0 1 4 0 V20.5 c0 4 -3 7 -7 7 "
        "H15.5 c-2.8 0 -4.6 -1.6 -6 -3.8 L5.6 18.4 c-0.9 -1.5 0.7 -3.1 2.2 -2.2 Z")
KNUCKLES = "M12 12 V15.5 M16 12 V15.5 M20 12 V15.5 M8 16.2 Q10.5 18.6 13 17.6"

shapes = {
    "default": ((3, 2), arrow()),
    "pointer": ((13, 2), f'<path d="{HAND}" fill="#fff" {LINE}/>'
                         f'<path d="M15 12.5 V17 M19 13.5 V17 M23 15 V17.5" stroke="#000" stroke-width="1" stroke-linecap="round"/>'),
    "text": ((16, 16), '<g fill="none" stroke-linecap="round">'
                       '<path d="M12 5 H14.5 Q16 5 16 7 Q16 5 17.5 5 H20 M16 7 V25 M12 27 H14.5 Q16 27 16 25 Q16 27 17.5 27 H20" stroke="#fff" stroke-width="3.6"/>'
                       '<path d="M12 5 H14.5 Q16 5 16 7 Q16 5 17.5 5 H20 M16 7 V25 M12 27 H14.5 Q16 27 16 25 Q16 27 17.5 27 H20" stroke="#000" stroke-width="1.5"/>'
                       '</g>'),
    "crosshair": ((16, 16), '<g stroke-linecap="square">'
                            '<path d="M16 4 V13 M16 19 V28 M4 16 H13 M19 16 H28" stroke="#fff" stroke-width="3.5"/>'
                            '<path d="M16 4 V13 M16 19 V28 M4 16 H13 M19 16 H28" stroke="#000" stroke-width="1.5"/>'
                            '</g>'),
    "move": ((16, 16), f'<path d="{FIST}" fill="#fff" {LINE}/>'
                       f'<path d="{KNUCKLES}" fill="none" stroke="#000" stroke-width="1" stroke-linecap="round"/>'),
    "ew-resize": ((16, 16), double(0, WIDE)),
    "ns-resize": ((16, 16), double(90)),
    "nwse-resize": ((16, 16), double(45)),
    "nesw-resize": ((16, 16), double(-45)),
    "not-allowed": ((16, 16), '<circle cx="16" cy="16" r="10" fill="none" stroke="#fff" stroke-width="6"/>'
                              '<path d="M9 9 L23 23" stroke="#fff" stroke-width="6" stroke-linecap="round"/>'
                              '<circle cx="16" cy="16" r="10" fill="none" stroke="#000" stroke-width="3"/>'
                              '<path d="M9.2 9.2 L22.8 22.8" stroke="#000" stroke-width="3"/>'),
    "help": ((3, 2), arrow()
             + '<text x="24" y="28" font-family="Noto Sans" font-weight="bold" font-size="14" text-anchor="middle" '
               'fill="#000" stroke="#fff" stroke-width="3" paint-order="stroke">?</text>'),
}

# Spinning, in frames
FRAMES, DELAY = 12, 55
animated = {
    "wait": ((16, 16), lambda t: ring(16, 16, 9, 3.5, t)),
    "progress": ((3, 2), lambda t: arrow() + ring(23, 23, 5, 2.5, t)),
}

# Every name apps ask for, onto the shapes above
aliases = {
    "default": ["left_ptr", "arrow", "top_left_arrow", "left_arrow", "context-menu", "alias", "copy",
                "dnd-copy", "dnd-link", "dnd-none", "zoom-in", "zoom-out", "center_ptr", "right_ptr"],
    "pointer": ["hand", "hand1", "hand2", "pointing_hand", "grab", "openhand"],
    "text": ["xterm", "ibeam", "vertical-text"],
    "crosshair": ["cross", "tcross", "cell", "plus", "color-picker"],
    "move": ["fleur", "all-scroll", "size_all", "grabbing", "closedhand", "dnd-move"],
    "ew-resize": ["e-resize", "w-resize", "col-resize", "sb_h_double_arrow", "size_hor", "h_double_arrow",
                  "left_side", "right_side", "split_h"],
    "ns-resize": ["n-resize", "s-resize", "row-resize", "sb_v_double_arrow", "size_ver", "v_double_arrow",
                  "top_side", "bottom_side", "split_v"],
    "nwse-resize": ["nw-resize", "se-resize", "size_fdiag", "bd_double_arrow", "top_left_corner",
                    "bottom_right_corner"],
    "nesw-resize": ["ne-resize", "sw-resize", "size_bdiag", "fd_double_arrow", "top_right_corner",
                    "bottom_left_corner"],
    "not-allowed": ["no-drop", "forbidden", "crossed_circle", "circle", "dnd-no-drop", "pirate", "X_cursor"],
    "help": ["question_arrow", "whats_this", "left_ptr_help", "dnd-ask"],
    "wait": ["watch"],
    "progress": ["left_ptr_watch", "half-busy"],
}


def svg(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="32" height="32">{body}</svg>'


def render(body, size, tmp):
    src = os.path.join(tmp, "c.svg")
    png = os.path.join(tmp, "c.png")
    open(src, "w").write(svg(body))
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), src, "-o", png], check=True)
    return png


def pixels(png):
    """ARGB, premultiplied, as Xcursor wants them."""
    from PIL import Image
    im = Image.open(png).convert("RGBA")
    raw = im.tobytes()
    out = bytearray(len(raw))
    for i in range(0, len(raw), 4):
        r, g, b, a = raw[i:i + 4]
        out[i:i + 4] = bytes((b * a // 255, g * a // 255, r * a // 255, a))
    return im.size, bytes(out)


def xcursor(images):
    """images: [(size, (w, h), (xhot, yhot), delay, argb)]"""
    head = struct.pack("<4sIII", b"Xcur", 16, 0x10000, len(images))
    pos = 16 + 12 * len(images)
    toc, chunks = b"", b""
    for size, (w, h), (x, y), delay, argb in images:
        toc += struct.pack("<III", 0xFFFD0002, size, pos)
        chunk = struct.pack("<IIIIIIIII", 36, 0xFFFD0002, size, 1, w, h, x, y, delay) + argb
        chunks += chunk
        pos += len(chunk)
    return head + toc + chunks


def invert(body):
    return body.replace("#fff", "#TMP").replace("#000", "#fff").replace("#TMP", "#000")


# --- More styles, chosen in Appearance → Pointer -----------------------------------------

DOUBLE = "M3 16 L9 10 V14 H23 V10 L29 16 L23 22 V18 H9 V22 Z"
IBEAM = "M12 5 H14.5 Q16 5 16 7 Q16 5 17.5 5 H20 M16 7 V25 M12 27 H14.5 Q16 27 16 25 Q16 27 17.5 27 H20"
CROSS = "M16 4 V13 M16 19 V28 M4 16 H13 M19 16 H28"
FINGERS = "M15 12.5 V17 M19 13.5 V17 M23 15 V17.5"
CIRCLE = "M26 16 A10 10 0 1 1 6 16 A10 10 0 1 1 26 16 M9.2 9.2 L22.8 22.8"


class Vector:
    """A style drawn as paths: solid shapes, lines with an edge, a spinner ring."""
    body, edge, defs = "#fff", "#000", ""

    def solid(self, d):
        return f'<path d="{d}" fill="{self.body}" stroke="{self.edge}" stroke-width="1.7" stroke-linejoin="round"/>'

    def line(self, d, w=1.6, cap="round"):
        return (f'<path d="{d}" fill="none" stroke="{self.edge}" stroke-width="{w + 2.4}" stroke-linecap="{cap}" stroke-linejoin="round"/>'
                f'<path d="{d}" fill="none" stroke="{self.body}" stroke-width="{w}" stroke-linecap="{cap}" stroke-linejoin="round"/>')

    def inner(self, d):
        return f'<path d="{d}" fill="none" stroke="{self.edge}" stroke-width="1" stroke-linecap="round"/>'

    def ring(self, cx, cy, r, w, turn):
        return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{self.edge}" stroke-width="{w + 2.4}"/>'
                f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{self.body}" stroke-opacity="0.3" stroke-width="{w}"/>'
                f'<g transform="rotate({turn * 360} {cx} {cy})"><path d="M{cx} {cy - r} A{r} {r} 0 0 1 {cx + r} {cy}" '
                f'fill="none" stroke="{self.body}" stroke-width="{w}" stroke-linecap="round"/></g>')


class Outline(Vector):
    """Only a white line with a black edge, almost clear inside."""
    body, edge = "#fff", "#000"

    def solid(self, d):
        return (f'<path d="{d}" fill="none" stroke="#000" stroke-width="3.6" stroke-linejoin="round"/>'
                f'<path d="{d}" fill="#fff" fill-opacity="0.12" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/>')

    def line(self, d, w=1.6, cap="round"):
        return super().line(d, 1.6, cap)

    def inner(self, d):
        return ""

    def ring(self, cx, cy, r, w, turn):
        return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#000" stroke-width="3.6"/>'
                f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#fff" stroke-opacity="0.35" stroke-width="1.6"/>'
                f'<g transform="rotate({turn * 360} {cx} {cy})"><path d="M{cx} {cy - r} A{r} {r} 0 0 1 {cx + r} {cy}" '
                f'fill="none" stroke="#22d3ee" stroke-width="2.4" stroke-linecap="round"/></g>')


def vector(st):
    """The thirteen shapes drawn in a style: (shapes, animated) as above."""
    turned = lambda deg: f'<g transform="rotate({deg} 16 16)">{st.solid(DOUBLE)}</g>'
    question = (f'<text x="24" y="28" font-family="Noto Sans" font-weight="bold" font-size="14" text-anchor="middle" '
                f'fill="{st.body}" stroke="{st.edge}" stroke-width="3" paint-order="stroke">?</text>')
    d = st.defs
    return ({
        "default": ((3, 2), d + st.solid(ARROW)),
        "pointer": ((13, 2), d + st.solid(HAND) + st.inner(FINGERS)),
        "text": ((16, 16), d + st.line(IBEAM)),
        "crosshair": ((16, 16), d + st.line(CROSS, 1.6, "square")),
        "move": ((16, 16), d + st.solid(FIST) + st.inner(KNUCKLES)),
        "ew-resize": ((16, 16), d + st.solid(WIDE)),
        "ns-resize": ((16, 16), d + turned(90)),
        "nwse-resize": ((16, 16), d + turned(45)),
        "nesw-resize": ((16, 16), d + turned(-45)),
        "not-allowed": ((16, 16), d + st.line(CIRCLE, 3, "round")),
        "help": ((3, 2), d + st.solid(ARROW) + question),
    }, {
        "wait": ((16, 16), lambda t: d + st.ring(16, 16, 9, 3.5, t)),
        "progress": ((3, 2), lambda t: d + st.solid(ARROW) + st.ring(23, 23, 5, 2.5, t)),
    })


# Pixel: drawn cell by cell like the installer's wordmark. W white, C cyan, B black;
# the black edge is added around white and cyan by itself where a map has none.
PIX_ARROW = """W
WW
WWW
WWWW
WWWWW
WWWWWW
WWWWWWW
WWWWWWWW
WWWWWWWWW
WWWWWWWWWW
WWWWWW
WWWWWW
WW..WWW
W...WWW
.....WWW
.....WWW
......W"""
PIX_HAND = """...WW
...WW
...WW
...WW
...WWWWW
...WWWWWWWW
...WWWWWWWWW
WW.WWWWWWWWW
WWWWWWWWWWWW
.WWWWWWWWWWW
..WWWWWWWWWW
..WWWWWWWWW
...WWWWWWWW
...WWWWWWWW"""
PIX_FIST = """..WW.WW.WW.WW
..WW.WW.WW.WW
.WWWWWWWWWWWW
.WWWWWWWWWWWW
WWWWWWWWWWWWW
WWWWWWWWWWWWW
.WWWWWWWWWWWW
..WWWWWWWWWWW
...WWWWWWWWW
....WWWWWWW
....WWWWWWW"""
PIX_IBEAM = """WW.WW
..W
..W
..W
..W
..W
..W
..W
..W
..W
..W
WW.WW"""
PIX_QUESTION = """.WWW.
W...W
....W
...W.
..W..
.....
..W.."""


def cells(text):
    return {(x, y): ch for y, row in enumerate(text.split("\n")) for x, ch in enumerate(row) if ch in "WC"}


def edged(fill):
    """Add a black edge (8 neighbours) around the filled cells."""
    out = dict(fill)
    for (x, y) in fill:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                out.setdefault((x + dx, y + dy), "B")
    return out


def draw(grid, x0, y0, p):
    """Cells as squares of p units with the top-left cell's corner at (x0, y0)."""
    colour = {"W": "#fff", "C": "#22d3ee", "B": "#000"}
    mx = min(x for x, _ in grid)
    my = min(y for _, y in grid)
    return '<g shape-rendering="crispEdges">' + "".join(
        f'<rect x="{x0 + (x - mx) * p:.2f}" y="{y0 + (y - my) * p:.2f}" width="{p + 0.02:.2f}" height="{p + 0.02:.2f}" fill="{colour[c]}"/>'
        for (x, y), c in sorted(grid.items())) + "</g>"


def centred(grid, p):
    w = max(x for x, _ in grid) - min(x for x, _ in grid) + 1
    h = max(y for _, y in grid) - min(y for _, y in grid) + 1
    return draw(grid, 16 - w * p / 2, 16 - h * p / 2, p)


def two_way(n=19, half=5, shaft=1):
    """A double arrow along x: shaft and two heads."""
    fill = {(x, y): "W" for x in range(n) for y in range(half - shaft, half + shaft + 1)}
    for x in range(half + 1):
        for y in range(half - x, half + x + 1):
            fill[(x, y)] = fill[(n - 1 - x, y)] = "W"
    return fill


def diagonal(n=13):
    fill = {}
    for i in range(n):
        fill[(i, i)] = "W"
        if i < n - 1:
            fill[(i + 1, i)] = "W"
    for x in range(4):
        for y in range(4):
            if x + y <= 3:
                fill[(x, y)] = fill[(n - x, n - 1 - y)] = "W"
    return fill


def hourglass(t):
    """The hourglass of wait, its sand running down as t goes from 0 to 1."""
    top = [(x, y) for y in range(3, 8) for x in range(11) if abs(x - 5) <= {3: 3, 4: 3, 5: 2, 6: 1, 7: 0}[y]]
    bottom = [(x, y) for y in range(8, 12) for x in range(11) if abs(x - 5) <= {8: 1, 9: 2, 10: 3, 11: 3}[y]]
    fill = {(x, y): "W" for x in range(11) for y in (1, 13)}
    fill.update({c: "W" for c in top + bottom})
    left = round(len(top) * (1 - t))
    for c in sorted(top, key=lambda c: (-c[1], abs(c[0] - 5)))[:left]:
        fill[c] = "C"
    for c in sorted(bottom, key=lambda c: (-c[1], abs(c[0] - 5)))[:len(top) - left]:
        fill[c] = "C"
    if 0 < t < 1:
        fill[(5, 7)] = "C"
    grid = edged(fill)
    for x in range(11):
        grid[(x, 0)] = grid[(x, 2)] = grid[(x, 12)] = grid[(x, 14)] = "B"
    return grid


def not_allowed():
    fill = {}
    for x in range(15):
        for y in range(15):
            r = math.hypot(x - 7, y - 7)
            if 4.6 <= r <= 6.6 or (abs(x - y) <= 0.5 and r < 5):
                fill[(x, y)] = "W"
    return fill


def pixel():
    arrow = edged(cells(PIX_ARROW))
    question = {(x + 13, y + 9): c for (x, y), c in edged(cells(PIX_QUESTION)).items()}
    turn = lambda g: {(y, x): c for (x, y), c in g.items()}
    mirror = lambda g: {(-x, y): c for (x, y), c in g.items()}
    plus = {(x, 7): "W" for x in range(15) if abs(x - 7) > 1}
    plus.update({(7, y): "W" for y in range(15) if abs(y - 7) > 1})
    small = lambda t: {(x + 11, y + 10): c for (x, y), c in hourglass(t).items()}
    return ({
        "default": ((3, 2), draw(arrow, 1.5, 0.5, 1.5)),
        "pointer": ((11, 2), draw(edged(cells(PIX_HAND)), 6.5, 0.5, 1.75)),
        "text": ((16, 16), centred(edged(cells(PIX_IBEAM)), 2)),
        "crosshair": ((16, 16), centred(edged(plus), 1.75)),
        "move": ((16, 16), centred(edged(cells(PIX_FIST)), 1.75)),
        "ew-resize": ((16, 16), centred(edged(two_way()), 1.4)),
        "ns-resize": ((16, 16), centred(turn(edged(two_way(15, 3, 0))), 1.75)),
        "nwse-resize": ((16, 16), centred(edged(diagonal()), 1.75)),
        "nesw-resize": ((16, 16), centred(mirror(edged(diagonal())), 1.75)),
        "not-allowed": ((16, 16), centred(edged(not_allowed()), 1.75)),
        "help": ((3, 2), draw({**arrow, **question}, 1.5, 0.5, 1.5)),
    }, {
        "wait": ((16, 16), lambda t: centred(hourglass(t), 1.75)),
        "progress": ((3, 2), lambda t: draw({**arrow, **small(t)}, 1.5, 0.5, 1.25)),
    })


def build(name, comment, shapes, animated, paint=lambda b: b):
    theme = os.path.join(here, name)
    shutil.rmtree(theme, ignore_errors=True)
    os.makedirs(os.path.join(theme, "cursors"))
    open(os.path.join(theme, "index.theme"), "w").write(
        f"[Icon Theme]\nName={name}\nComment={comment}\nInherits=Adwaita\n")
    with tempfile.TemporaryDirectory() as tmp:
        def hot(spot, size):
            return (round(spot[0] * size / 32), round(spot[1] * size / 32))

        for shape, (spot, body) in shapes.items():
            images = []
            for s in sizes:
                wh, argb = pixels(render(paint(body), s, tmp))
                images.append((s, wh, hot(spot, s), 0, argb))
            open(os.path.join(theme, "cursors", shape), "wb").write(xcursor(images))
        for shape, (spot, frame) in animated.items():
            images = []
            for s in sizes:
                for i in range(FRAMES):
                    wh, argb = pixels(render(paint(frame(i / FRAMES)), s, tmp))
                    images.append((s, wh, hot(spot, s), DELAY, argb))
            open(os.path.join(theme, "cursors", shape), "wb").write(xcursor(images))
    for target, names in aliases.items():
        for n in names:
            os.symlink(target, os.path.join(theme, "cursors", n))


def main():
    build("Yunagi", "Yunagi's pointers", shapes, animated)
    build("Yunagi-Black", "Yunagi's pointers, black", shapes, animated, invert)
    build("Yunagi-Outline", "Yunagi's pointers, outline", *vector(Outline()))
    build("Yunagi-Pixel", "Yunagi's pointers, pixel", *pixel())


if __name__ == "__main__":
    main()
