#!/usr/bin/env python3
"""Draws a picture with real touches on the Playground canvas.

    iphantom playground && iphantom tap Draw && examples/draw.py picture.png --assistivetouch-off

Turn AssistiveTouch off first (Settings > Accessibility > Touch). Its button floats over the canvas and takes
the touches, which then land in its menu and in other apps. The phone can't be asked, so the flag is your word.

Flat, cartoon-like pictures come out best. A preview of the plan lands in .iphantom/preview.png."""
import math, os, subprocess, sys

ROOT = os.path.join(os.path.dirname(os.path.realpath(__file__)), "..")
CLI = f"{ROOT}/iphantom"


def draw(plan, width, height):
    """plan: (brush, paint, [(x, y), ...]) in a width x height frame, scaled to the paper."""
    if "--assistivetouch-off" not in sys.argv:
        sys.exit("Turn AssistiveTouch off on the iPhone, then add --assistivetouch-off")
    w, h = map(float, subprocess.run([CLI, "size"], capture_output=True, text=True, check=True).stdout.split())
    paper = h - 200  # the palette is the bottom 200 points
    k = min((w - 36) / width, (paper - 66) / height)  # clear of the screen edges, where swipes belong to iOS
    left, top = (w - width * k) / 2, 50 + (paper - 66 - height * k) / 2
    groups = []
    for b, p, l in plan:
        if not groups or groups[-1][0] != (b, p):
            groups.append(((b, p), []))
        groups[-1][1].append([(left + x * k, top + y * k) for x, y in l])
    words, now = [], 0.1

    def flush():
        nonlocal words, now
        # touches land on whatever is in front, and a batch can't be called back: look before each one, keep them short
        front = subprocess.run([CLI, "front"], capture_output=True, text=True).stdout.strip()
        if not front.endswith(".playground"):
            sys.exit(f"stopped: {front or 'unknown app'} is in front, not the Playground")
        r = subprocess.run([CLI, "strokes", "-"], input=" ".join(words), capture_output=True, text=True)
        if r.stdout.strip() != "ok":
            sys.exit(r.stdout + r.stderr)
        words, now = [], 0.1

    for (b, p), lines in groups:
        for x, y in ((p % 15 + 0.5) * w / 15, paper + (p // 15 + 0.5) * 16), ((b + 0.5) * w / 5, paper + 148):
            words.append(f"{x:.1f},{y:.1f},{now:.3f},{x:.1f},{y:.1f},{now + 0.04:.3f}")
            now += 0.09
        # One paint at a time, so four fingers can share it. They land together and lift together: when one
        # finger lifts before the others, or lands as another lifts, iOS can mix them up and join their lines.
        for i in range(0, len(lines), 4):
            four = []
            for l in lines[i:i + 4]:
                pts, far = [l[0]], [0.0]
                for a, c in zip(l, l[1:]):
                    n = max(1, math.ceil(math.dist(a, c) / 14))
                    for j in range(1, n + 1):
                        pts.append((a[0] + (c[0] - a[0]) * j / n, a[1] + (c[1] - a[1]) * j / n))
                        far.append(far[-1] + math.dist(a, c) / n)
                if len(pts) == 1:
                    pts, far = pts * 2, [0.0, 0.0]
                four.append((pts, far))
            took = max(0.05, max(max(far[-1] / 1300, 0.004 * len(far)) for _, far in four))
            for pts, far in four:
                last = len(pts) - 1  # a little of the time goes by point count, so it always moves on, and all end at `took`
                words.append(",".join(f"{x:.1f},{y:.1f},{now + took * (0.8 * d / (far[-1] or 1) + 0.2 * j / last if j < last else 1):.4f}"
                                      for j, ((x, y), d) in enumerate(zip(pts, far))))
            now += took + 0.1
            if now > 1:
                flush()
    if words:
        flush()


def trace(picture):
    tool, src = f"{ROOT}/.iphantom/trace", f"{ROOT}/examples/trace.swift"
    if not os.path.exists(tool) or os.path.getmtime(tool) < os.path.getmtime(src):
        subprocess.run(["swiftc", "-O", src, "-o", tool], check=True)
    out = f"{ROOT}/.iphantom/strokes.txt"
    subprocess.run([tool, picture, "339", out, f"{ROOT}/.iphantom/preview.png"], check=True)
    plan = []
    for l in open(out):
        b, p, *pts = l.split()
        plan.append((int(b), int(p), [tuple(map(float, q.split(","))) for q in pts]))
    return plan


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    strokes = trace(sys.argv[1])
    if "--plan" not in sys.argv:
        draw(strokes, 339, max(y for _, _, l in strokes for _, y in l) + 1)
