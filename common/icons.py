#!/usr/bin/env python3
"""The icons of Kaku, Kazu and Utsu.

icons.py                          draws kaku/kaku.svg, kazu/kazu.svg and utsu/utsu.svg
icons.py --colors FILE --out DIR  draws DIR/yunagi-kaku.svg … in a theme's colours: the
                                  three of "mark" in Yunagi's colors.json (as the mark has)
"""
import json
import os
import sys

here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YUNAGI = ["#4ade80", "#22d3ee", "#e879f9"]

# Seen from the front, each piece with a hard shadow straight below; Yunagi's gradient
# (green, cyan, magenta) for the accent, dark slate and muted greys for the rest
DEFS = '''<defs>
  <linearGradient id="y" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#4ade80"/>
    <stop offset="0.55" stop-color="#22d3ee"/>
    <stop offset="1" stop-color="#e879f9"/>
  </linearGradient>
  <linearGradient id="yh" x1="0" y1="0" x2="1" y2="0">
    <stop offset="0" stop-color="#4ade80"/>
    <stop offset="0.55" stop-color="#22d3ee"/>
    <stop offset="1" stop-color="#e879f9"/>
  </linearGradient>
</defs>'''


def svg(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">{DEFS}{body}</svg>'


def piece(shape, fill, drop=8, extra=""):
    """A shape and its hard shadow."""
    return (f'<g transform="translate(0 {drop})" fill="#000" opacity="0.35">{shape}</g>'
            f'<g fill="{fill}" {extra}>{shape}</g>')


def rect(x, y, w, h, r):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"/>'


# Kaku: a pale page, a title in the gradient, muted lines, a cursor in magenta
kaku = svg(
    piece(rect(116, 64, 280, 384, 22), "#dce6ec")
    + piece(rect(156, 112, 150, 30, 15), "url(#yh)", 5)
    + "".join(piece(rect(156, y, w, 18, 9), "#5f707b", 4) for y, w in [(184, 200), (226, 200), (268, 170), (310, 200)])
    + piece(rect(156, 352, 110, 18, 9), "#5f707b", 4)
    + piece(rect(280, 338, 16, 46, 8), "#e879f9", 5))

# Kazu: a dark body, a display in the gradient, muted keys, a tall equals key in magenta
keys = ""
for r in range(4):
    for c in range(3):
        if (r, c) == (3, 0):
            keys += piece(rect(140, 372, 110, 46, 10), "#3a4852", 4)
            continue
        if (r, c) == (3, 1):
            continue
        keys += piece(rect(140 + c * 60, 216 + r * 52, 50, 42, 10), "#3a4852", 4)
kazu = svg(
    piece(rect(116, 56, 280, 400, 30), "#1e272d", 8, 'stroke="#2f3b42" stroke-width="4"')
    + piece(rect(140, 84, 232, 104, 16), "url(#y)", 5)
    + piece(rect(296, 150, 56, 14, 7), "#0f171b", 0, 'opacity="0.45"')
    + keys
    + piece(rect(320, 216, 52, 202, 12), "#e879f9", 4)
    + '<rect x="334" y="300" width="24" height="7" rx="3.5" fill="#1e272d" opacity="0.6"/>'
      '<rect x="334" y="316" width="24" height="7" rx="3.5" fill="#1e272d" opacity="0.6"/>')

# Utsu: a dark screen with lines, a part lifted off it in the gradient, inside corner marks
corners = ("M246 150 H226 a18 18 0 0 0 -18 18 V188 M412 188 V168 a18 18 0 0 0 -18 -18 H374 "
           "M374 386 H394 a18 18 0 0 0 18 -18 V348 M208 348 V368 a18 18 0 0 0 18 18 H246")
utsu = svg(
    piece(rect(64, 96, 320, 260, 22), "#1e272d", 8, 'stroke="#2f3b42" stroke-width="4"')
    + piece(rect(96, 130, 120, 18, 9), "#46555f", 4)
    + piece(rect(96, 166, 84, 18, 9), "#46555f", 4)
    + piece(rect(232, 176, 156, 186, 18), "url(#y)", 10)
    + piece(rect(258, 312, 70, 16, 8), "#0f171b", 0, 'opacity="0.35"')
    + f'<g transform="translate(0 6)"><path d="{corners}" fill="none" stroke="#000" stroke-opacity="0.35" stroke-width="20" stroke-linecap="round"/></g>'
    + f'<path d="{corners}" fill="none" stroke="#e879f9" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>')


def main(args):
    stops, out = YUNAGI, None
    if "--colors" in args:
        try:
            mark = json.load(open(args[args.index("--colors") + 1])).get("mark")
            if isinstance(mark, list) and len(mark) == 3:
                stops = mark
        except (OSError, ValueError):
            pass
    if "--out" in args:
        out = args[args.index("--out") + 1]
        os.makedirs(out, exist_ok=True)
    for n, s in [("kaku", kaku), ("kazu", kazu), ("utsu", utsu)]:
        for old, new in zip(YUNAGI, stops):
            s = s.replace(old, new)
        path = os.path.join(out, "yunagi-" + n + ".svg") if out else os.path.join(here, n, n + ".svg")
        with open(path, "w") as f:
            f.write(s)


main(sys.argv[1:])
