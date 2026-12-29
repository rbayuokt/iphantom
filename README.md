# iPhantom

Your AI agent gets a finger on a real iPhone. It can tap, swipe, pinch, drag
sliders, type and read the screen in any app, over a USB cable, with no jailbreak.

<p align="center">
  <img src="docs/demo.gif" alt="An iPhone 11 Pro on a desk while iPhantom paints the Mona Lisa on it, one finger stroke at a time" width="360" />
</p>

That is a real iPhone 11 Pro with nobody touching it, sped up from a bit over 4 minutes.

Paste this to your agent (Claude Code, Codex, or anything that can run a shell on your Mac):

```text
Install iPhantom so you can control my iPhone:
clone https://github.com/rbayuokt/iphantom into ~/iphantom, read AGENTS.md there and
follow its Setup. Do every step you can yourself, and tell me plainly when you need me
to do something on the phone or in Xcode.
```

After that, ask in your own words:

```text
Open Settings on my iPhone and scroll to the bottom.
Drag the video to the middle and tell me what the screen shows.
Swipe through the first five pages of my app and screenshot each one.
```

## Why I made this

I check app builds on my own iPhone, and my agent could only tell me where to tap. I
didn't want to be the finger.

iPhone Mirroring isn't an option for me, and the touch support in pymobiledevice3 needs
iOS 27 while my phone is on 26.2. XCUITest can already touch any app on a phone, so this
is a small test runner that never finishes and takes its orders over USB.

## What you need

- A Mac with Xcode and [Homebrew](https://brew.sh)
- An iPhone on iOS 26 or later, on a cable, with Developer Mode on
- An Apple ID signed in to Xcode. A free one works, but its signature lasts about 7 days,
  then `iphantom up` has to build again

Tested on one phone so far: an iPhone 11 Pro on iOS 26.2, with Xcode 27.1.

`install.sh` covers the rest, and `iphantom doctor` says what is still missing and who has
to fix it, the agent or you. Three things always need a person: signing in to Xcode,
turning on Developer Mode, and trusting the certificate on the phone the first time.

## Commands

Positions are in phone points, the same numbers `see` prints.

| Command | Does |
| --- | --- |
| `iphantom doctor` | Lists what is ready and what is missing |
| `iphantom up` / `down` | Starts or stops the runner on the phone |
| `iphantom front` / `apps` | Bundle id of the app in front, or of every installed app |
| `iphantom see` | Labelled things on screen, with their positions |
| `iphantom shot screen.png` | Screenshot |
| `iphantom wait "Done"` | Waits until the text is on screen |
| `iphantom tap 187 400` or `tap "Continue"` | Tap a point or a label. `tap x y 2` is a double tap |
| `iphantom press 187 400 1` | Long press, in seconds |
| `iphantom swipe up` | Swipe `up`, `down`, `left` or `right` |
| `iphantom slide 100 700 250 700` | Slow drag that rests before letting go, for sliders and video bars |
| `iphantom drag x1 y1 x2 y2 hold speed` | Any other drag, speed in points per second |
| `iphantom pinch 187 400 2` | Zooms in, `0.5` zooms out |
| `iphantom rotate 187 400 45` | Turns two fingers |
| `iphantom strokes ...` | Free paths with any number of fingers |
| `iphantom scroll-to "Privacy"` | Scrolls up until the text is on screen |
| `iphantom home` / `back` / `switcher` | Leaves the app, swipes from the left edge, opens the app switcher |
| `iphantom launch com.apple.Preferences` | Opens an app. `close` quits it, `open` opens a link |
| `iphantom type "hola"` / `key return` | Types into the focused field |
| `iphantom turn left` / `volume up` | Turns the screen, presses a volume button |

`tap`, `press` and `drag` also take a number of fingers, see `iphantom help`.

`ok` means the touch was sent. Whether it did the right thing is only known by looking
again, and the bundled skill tells agents to do that after every step.

## Staying in one app

Touches land on whatever is in front, and a touch that was sent can't be called back. For
long runs, name the app first:

```bash
IPHANTOM_ONLY=com.example.app iphantom tap "Continue"
```

If another app is in front, iPhantom stops instead of touching it. Turn AssistiveTouch off
for long runs too (Settings > Accessibility > Touch). Its button floats over every app, and
one of my own test runs hit it and carried on in the wrong app.

## MCP

For agents that take tools instead of a shell, `iphantom mcp` is an MCP server on stdio
with two tools: one runs any command above, one returns a screenshot.

```bash
claude mcp add iphantom -- iphantom mcp
```

## Drawing

`examples/draw.py` turns a picture into finger strokes and paints it on the canvas in the
Playground app, up to four fingers at a time. A cartoon Mona Lisa took 4,752 strokes and a
bit over 4 minutes on the iPhone 11 Pro. Flat, cartoon-like pictures come out best.

```bash
iphantom playground
iphantom tap Draw
examples/draw.py picture.png --assistivetouch-off
```

`examples/mona_lisa.py` draws a simpler one that is written in code, no picture needed.

## Touch marks

Open QuickTime Player, choose File > New Movie Recording and pick the iPhone as the
camera. Every tap then shows a pink ripple over that window, and every swipe a dot with a
trail. The marks are drawn on the Mac, because iOS doesn't let one app draw over another.

If they run early or late, start with `MARK_LAG=0.6 iphantom up` (seconds, 0.75 by
default).

## How it works

```text
iphantom               the command, Python with no packages
runner/                XCUITest runner that stays open on the phone
mac/                   touch marks over the QuickTime window
playground/, check.py  test app and the gesture check that reads it
examples/              drawing on the canvas
skills/iphantom/       how agents should drive the phone
```

A tap goes: `iphantom` → USB (usbmux) → a socket on the phone's loopback → XCUITest →
whatever app is in front.

The runner listens on the phone's loopback address only, so nothing on the Wi-Fi can reach
it, and it works in airplane mode. On the Mac the port is open to local programs while the
runner is up, so run `iphantom down` when you're done.

## Checking the gestures

The Playground app has a slider, a video-style bar, a pager, a list and a zoom box that
print their own values. `check.py` runs each gesture and compares what was asked with what moved.

```bash
iphantom up
iphantom playground
./check.py
iphantom playground remove
```

## Planned

None of this exists yet:

- Stress tests: repeat a flow many times and report where the app stops responding
- Benchmarks: compare builds on the same flow
- Before and after proof: short clips of only the phone view with the touch marks, kept
  small, with the raw recording deleted afterwards

## Limits

- Several fingers use private XCTest calls, so a new Xcode can break them
- `tap "label"` taps the middle of the thing, even when something else covers it
- Things without an accessibility label don't show in `see`, so the agent needs a screenshot
- The phone shows "Automation Running" while the runner is up
- Xcode films the screen during UI tests and leaves the films on the phone as System Data.
  The runner turns that off. Keep it off in `project.yml`, a long session can fill gigabytes

---

Created by [@rbayuokt](https://github.com/rbayuokt), made with ❤️ and 🎵
