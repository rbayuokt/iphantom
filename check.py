#!/usr/bin/env python3
"""Runs every gesture on the Playground app and checks what the phone really did. Needs `iphantom up` and `iphantom playground`."""
import os, re, subprocess, sys, time

CLI = os.path.join(os.path.dirname(os.path.realpath(__file__)), "iphantom")
failed = []


def ph(*a):
    r = subprocess.run([CLI, *map(str, a)], capture_output=True, text=True)
    if r.stderr.startswith("stopped:"):
        sys.exit(r.stderr.strip())  # the app is gone: no more touches
    return r.stdout.strip()


def state():
    v, f = {}, {}
    for m in re.finditer(r"\{\{([-\d.]+), ([-\d.]+)\}, \{([-\d.]+), ([-\d.]+)\}\}, identifier: '([\w-]+)'(?:, label: '(.*?)')?", ph("tree")):
        v[m[5]] = (m[6] or "").split(": ", 1)[-1].rstrip("% ptx°")
        f[m[5]] = [float(x) for x in m.groups()[:4]]
    return v, f


def step(name, key, good, *cmd):
    global now
    old = now[key]
    ph(*cmd)
    time.sleep(1.2)  # let scrolling settle
    now = state()[0]
    new = now[key]
    ok = good(float(old), float(new))
    print(f"{'ok  ' if ok else 'FAIL'} {name:15} {key}: {old} -> {new}", flush=True)
    if not ok:
        failed.append(name)


def middle(f):
    return f[0] + f[2] / 2, f[1] + f[3] / 2


v, f = state()
if "slider" not in f:
    sys.exit("Open the test app first: iphantom playground")
os.environ["IPHANTOM_ONLY"] = ph("front")
now = v
page_y = f["page-value"][1] + 80
x, y = middle(f["list"])
step("tap", "tap-box", lambda a, b: b == a + 1, "tap", *middle(f["tap-box"]))
step("long press", "hold-box", lambda a, b: b == a + 1, "press", *middle(f["hold-box"]), 1)
step("swipe left", "page-value", lambda a, b: b == a + 1, "swipe", "left", page_y)
step("swipe right", "page-value", lambda a, b: b == a - 1, "swipe", "right", page_y)
step("swipe up", "list-value", lambda a, b: b > a + 100, "drag", x, y + 80, x, y - 80, 0.05, 1200)
step("swipe down", "list-value", lambda a, b: b < a - 100, "drag", x, y - 80, x, y + 80, 0.05, 1200)
step("slow drag", "list-value", lambda a, b: 100 < b - a < 200, "drag", x, y + 80, x, y - 80, 0.1, 100)
step("fast flick", "list-value", lambda a, b: b > a + 800, "drag", x, y + 80, x, y - 80, 0, 4000)
for key in ("slider", "bar"):
    left, top, width, height = f[key]
    for want in (75, 50, 25):
        at = float(now[f"{key}-value"])
        step(f"{key} to {want}%", f"{key}-value", lambda a, b: abs(b - want) <= 4,
             "slide", left + at / 100 * width, top + height / 2, left + want / 100 * width, top + height / 2)
zx, zy = middle(f["zoom-box"])
step("double tap", "tap-box", lambda a, b: b == a + 2, "tap", *middle(f["tap-box"]), 2)
step("tap by label", "tap-box", lambda a, b: b == a + 1, "tap", "Tap: ")
step("pinch out 2x", "zoom-value", lambda a, b: 1.6 < b < 2.4, "pinch", zx, zy, 2)
step("pinch in 0.5x", "zoom-value", lambda a, b: 0.4 < b < 0.6, "pinch", zx, zy, 0.5)
step("rotate 45", "angle-value", lambda a, b: 38 < b < 52, "rotate", zx, zy, 45)
step("rotate -90", "angle-value", lambda a, b: -97 < b < -80, "rotate", zx, zy, -90)


def says(name, want, *cmd):
    ph(*cmd)
    time.sleep(1.2)
    got = ph("tree")
    ok = want in got
    print(f"{'ok  ' if ok else 'FAIL'} {name}", flush=True)
    if not ok:
        failed.append(name)


says("two-finger tap", "last: 2 finger tap", "tap", x, y, 1, 2)
says("two-finger drag", "last: 2 finger up", "drag", x, y + 60, x, y - 60, 0.05, 600, 0, 2)
says("open a link", "last: link iphantom-playground://hi", "open", "iphantom-playground://hi")
ph("tap", *middle(f["field"]))
says("type", "value: hola", "type", "hola")
says("delete key", "value: ho,", "key", "delete", 2)
ph("key", "return")
app = ph("front")
ph("home")
time.sleep(1)
left_app = ph("front") != app
print("ok   home" if left_app else "FAIL home")
ph("launch", app)
if not left_app:
    failed.append("home")
sys.exit(f"failed: {', '.join(failed)}" if failed else 0)
