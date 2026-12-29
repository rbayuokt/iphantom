#!/usr/bin/env python3
"""Draws a cartoon Mona Lisa with real touches on the Playground canvas.

    iphantom playground && iphantom tap Draw && examples/mona_lisa.py --assistivetouch-off

--preview out.svg writes a picture of the plan instead of touching the phone."""
import math, re, sys

from draw import draw

WIDTHS = [1.5, 3, 7, 16]  # the canvas brushes
W, H = 375, 612           # the design's size, scaled to the paper
HUES = dict(grey=0, red=1, peach=3, brown=4, tan=5, gold=6, cream=7, olive=9, green=10, blue=11)
INK = ("brown", 0)
plan = []                 # (brush, paint, [points])


def path(d):
    """SVG path with M, L, C and Z to points."""
    pts, start = [], None
    for c, nums in re.findall(r"([MLCZ])([^MLCZ]*)", d):
        n = [float(v) for v in re.findall(r"-?[\d.]+", nums)]
        p = list(zip(n[::2], n[1::2]))
        if c in "ML":
            pts += p
            start = start or p[0]
        elif c == "C":
            for i in range(0, len(p), 3):
                a, (b, e, f) = pts[-1], p[i:i + 3]
                m = max(4, int(math.dist(a, f) / 5))
                pts += [tuple((1 - t) ** 3 * a[k] + 3 * (1 - t) ** 2 * t * b[k] + 3 * (1 - t) * t * t * e[k] + t ** 3 * f[k] for k in (0, 1))
                        for t in (j / m for j in range(1, m + 1))]
        else:
            pts.append(start)
    return pts


def oval(x, y, rx, ry):
    return [(x + rx * math.cos(a / 24 * math.tau), y + ry * math.sin(a / 24 * math.tau)) for a in range(25)]


def mirror(pts):
    return [(376 - x, y) for x, y in pts]


def paint(color):
    return color[1] * 15 + HUES[color[0]]


def pen(color, brush, *lines):
    plan.extend((brush, paint(color), l) for l in lines)


def shape(color, pts, brush=2, edge=INK):
    """Fill side to side, go round the rim in the same paint, then outline."""
    r, gap = WIDTHS[brush] / 2, WIDTHS[brush] * 0.8
    y = min(p[1] for p in pts) + r * 0.7
    while y < max(p[1] for p in pts):
        xs = sorted(a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]) for a, b in zip(pts, pts[1:]) if (a[1] <= y) != (b[1] <= y))
        for x0, x1 in zip(xs[::2], xs[1::2]):
            if x1 - x0 > 2 * r:
                pen(color, brush, [(x0 + r, y), (x1 - r, y)])
        y += gap
    pen(color, 2 if brush == 3 else 1, pts)
    if edge:
        pen(edge, 1, pts)


def design():
    # sky, mountains, land
    shape(("blue", 6), path("M0 0L375 0L375 215L0 215Z"), 3, None)
    shape(("green", 5), path("M0 175L28 120L46 146L70 92L98 150L118 128L130 225L0 225Z"))
    shape(("green", 5), path("M250 225L262 118L286 144L314 78L338 134L356 112L375 142L375 225Z"))
    pen(("cream", 7), 2, path("M61 116L70 100L79 118"), path("M304 104L314 87L323 106"))
    shape(("olive", 5), path("M0 212C40 196 90 206 130 214L130 325L0 325Z"), 3)
    shape(("olive", 5), path("M245 208C290 196 340 204 375 198L375 325L245 325Z"), 3)
    pen(INK, 3, path("M112 238C70 226 40 240 62 254C86 266 104 268 80 286C62 298 34 294 20 316"))
    pen(("cream", 6), 2, path("M112 238C70 226 40 240 62 254C86 266 104 268 80 286C62 298 34 294 20 316"))
    pen(("blue", 5), 3, path("M262 284C300 276 340 288 366 278"))
    pen(INK, 2, path("M280 268C305 256 340 256 366 266"))
    pen(INK, 1, *[path(f"M{x} 284L{x} 264") for x in (294, 312, 330, 348)])
    # wall
    shape(("brown", 2), path("M0 334L375 334L375 612L0 612Z"), 3, None)
    shape(("tan", 4), path("M0 318L375 318L375 336L0 336Z"))
    # hair behind, body
    hair = ("brown", 2)
    shape(hair, path("M188 44C112 44 98 116 100 196C101 266 90 316 106 362C150 384 226 384 270 362C286 316 275 266 276 196C278 116 264 44 188 44Z"))
    shape(("olive", 2), path("M56 612C48 490 76 384 136 356L240 356C300 384 328 490 320 612Z"))
    # neck, neckline, folds
    skin, shade = ("tan", 7), ("tan", 6)
    shape(skin, path("M158 262L158 318C152 334 130 342 128 358C152 398 224 398 248 358C246 342 224 334 218 318L218 262Z"))
    shape(shade, path("M159 284C172 304 204 304 217 284L217 304C204 320 172 320 159 304Z"), 1, None)
    pen(("gold", 6), 2, path("M126 360C150 404 226 404 250 360"))
    pen(INK, 1, path("M130 356C154 396 222 396 246 356"), path("M121 364C146 412 230 412 255 364"))
    pen(("olive", 4), 1, *[path(f"M{x} {y}C{x - 5} 440 {x + 5} 465 {x} 492") for x, y in ((146, 412), (167, 418), (188, 420), (209, 418), (230, 412))])
    # face
    shape(skin, path("M188 98C142 98 121 132 121 184C121 244 152 292 188 292C224 292 255 244 255 184C255 132 234 98 188 98Z"))
    for x in (143, 233):
        shape(("peach", 7), oval(x, 226, 11, 7), 1, None)
    for x in (161, 215):
        shape(("grey", 7), oval(x, 184, 16, 10), 1)
        shape(("brown", 3), oval(x + 1, 184, 6.5, 7.5), 1)
        pen(INK, 2, [(x + 1, 184), (x + 1.5, 184.5)])
        pen(("grey", 7), 1, [(x - 1.5, 181), (x - 1, 181)])
        pen(INK, 1, path(f"M{x - 18} 184C{x - 10} 170 {x + 10} 170 {x + 18} 184"), path(f"M{x - 17} 182C{x - 10} 169 {x + 10} 169 {x + 17} 182"))
        pen(shade, 1, path(f"M{x - 14} 168C{x - 7} 161 {x + 7} 161 {x + 14} 168"))
    pen(INK, 1, path("M192 190C188 206 180 216 183 223C187 229 196 229 200 224"))
    shape(("red", 6), path("M172 252C180 247 186 249 189 251C193 249 199 247 206 251C200 262 180 263 172 252Z"), 1, None)
    pen(INK, 1, path("M163 247C174 257 203 258 216 245"))
    pen(shade, 1, path("M180 272C186 275 193 275 198 272"))
    # hair in front, both sides, and its waves
    side = path("M188 92C152 96 131 126 125 172C121 212 130 250 139 296C140 330 130 354 116 366C98 322 106 262 102 198C100 108 130 46 188 46Z")
    shape(hair, side)
    shape(hair, mirror(side))
    waves = [path("M178 54C140 62 116 108 113 168"), path("M112 200C108 236 124 260 116 296C112 318 122 332 116 346"), path("M122 226C120 252 134 274 126 304")]
    pen(("brown", 4), 1, *waves, *map(mirror, waves))
    # sleeves
    for s in (path("M92 412C58 452 44 520 58 566C96 588 150 582 190 566L184 524C146 524 128 476 122 424C114 410 102 406 92 412Z"),
              path("M284 412C318 452 332 520 318 570C280 594 226 588 186 572L196 532C234 530 248 476 254 424C262 410 274 406 284 412Z")):
        shape(("gold", 4), s)
    folds = [path("M88 436C70 474 64 520 74 560"), path("M102 440C90 480 92 528 110 566"), path("M114 462C114 500 126 536 152 560")]
    pen(("gold", 6), 1, *folds, *map(mirror, folds))
    # hands, the front one over the other
    shape(skin, path("M196 544C160 540 128 548 114 558C106 568 116 576 134 574C172 578 212 576 238 560Z"), 1)
    shape(skin, path("M264 502C230 492 190 502 158 518C146 525 150 535 161 534C156 543 165 550 174 546C174 555 185 558 193 552C200 560 212 558 222 551C248 552 272 541 275 525C277 513 272 505 264 502Z"), 1)
    pen(INK, 1, path("M161 534C176 530 190 524 204 519"), path("M174 546C188 541 202 534 215 528"), path("M193 552C205 547 216 541 227 535"))
    # chair arm
    shape(("brown", 3), path("M36 592C120 582 256 582 340 592L340 612L36 612Z"))


def preview(file):
    import colorsys
    hs = [(0, 0), (.01, .75), (.04, .7), (.06, .5), (.08, .7), (.09, .4), (.11, .6), (.12, .3), (.15, .55), (.2, .35), (.35, .25), (.52, .25), (.57, .6), (.58, .35), (.09, .85)]
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{2 * W}" height="{2 * H}" viewBox="0 0 {W} {H}" fill="none" stroke-linecap="round" stroke-linejoin="round"><rect width="{W}" height="{H}" fill="#fff"/>']
    for b, p, l in plan:
        c = "".join(f"{round(v * 255):02x}" for v in colorsys.hsv_to_rgb(*hs[p % 15], (p // 15) / 7 * .94 + .06))
        out.append(f'<polyline stroke="#{c}" stroke-width="{WIDTHS[b]}" points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in l)}"/>')
    open(file, "w").write("\n".join(out) + "</svg>")


design()
if sys.argv[1:2] == ["--preview"]:
    preview(sys.argv[2])
else:
    draw(plan, W, H)
print(len(plan), "strokes")
