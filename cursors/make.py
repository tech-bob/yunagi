#!/usr/bin/env python3
"""Yunagi's pointers: plain ones in the Windows way, drawn here as SVG on a 32 px grid,
rendered with rsvg-convert and packed as Xcursor themes: Yunagi/ (white with a black edge)
and Yunagi-Black/ (black with a white edge), chosen in Appearance → Pointer. Run it after a change
and commit the result: install copies Yunagi/ as it is, without building."""
import os
import shutil
import struct
import subprocess
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
# Theme name → swap white and black
themes = {"Yunagi": False, "Yunagi-Black": True}
sizes = [24, 32, 48, 64]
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


def double(rotate):
    body = ('<path d="M3 16 L9 10 V14 H23 V10 L29 16 L23 22 V18 H9 V22 Z" '
            f'fill="#fff" {LINE}/>')
    return f'<g transform="rotate({rotate} 16 16)">{body}</g>'


HAND = ("M11 4 a2 2 0 0 1 4 0 V12.5 a2 2 0 0 1 4 0 V13.5 a2 2 0 0 1 4 0 V15 a2 2 0 0 1 4 0 "
        "V21.5 c0 4.2 -3 7.5 -7.2 7.5 H17 c-2.6 0 -4.2 -1.2 -5.6 -3.2 L5.6 18.6 "
        "c-1.1 -1.5 0.6 -3.4 2.3 -2.4 L11 18.4 Z")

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
    "move": ((16, 16), '<path d="M16 2 L21 7 H18 V14 H25 V11 L30 16 L25 21 V18 H18 V25 H21 L16 30 L11 25 H14 V18 '
                       f'H7 V21 L2 16 L7 11 V14 H14 V7 H11 Z" fill="#fff" {LINE}/>'),
    "ew-resize": ((16, 16), double(0)),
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


def build(name, black):
    theme = os.path.join(here, name)
    shutil.rmtree(theme, ignore_errors=True)
    os.makedirs(os.path.join(theme, "cursors"))
    comment = "Yunagi's pointers, black" if black else "Yunagi's pointers"
    open(os.path.join(theme, "index.theme"), "w").write(
        f"[Icon Theme]\nName={name}\nComment={comment}\nInherits=Adwaita\n")
    paint = invert if black else (lambda b: b)
    with tempfile.TemporaryDirectory() as tmp:
        def hot(spot, size):
            return (round(spot[0] * size / 32), round(spot[1] * size / 32))

        for name, (spot, body) in shapes.items():
            images = []
            for s in sizes:
                wh, argb = pixels(render(paint(body), s, tmp))
                images.append((s, wh, hot(spot, s), 0, argb))
            open(os.path.join(theme, "cursors", name), "wb").write(xcursor(images))
        for name, (spot, frame) in animated.items():
            images = []
            for s in sizes:
                for i in range(FRAMES):
                    wh, argb = pixels(render(paint(frame(i / FRAMES)), s, tmp))
                    images.append((s, wh, hot(spot, s), DELAY, argb))
            open(os.path.join(theme, "cursors", name), "wb").write(xcursor(images))
    for target, names in aliases.items():
        for n in names:
            os.symlink(target, os.path.join(theme, "cursors", n))


def main():
    for name, black in themes.items():
        build(name, black)


if __name__ == "__main__":
    main()
