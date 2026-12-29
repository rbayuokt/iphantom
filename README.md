# iPhantom

Your AI agent gets a finger on a real iPhone. It can tap, swipe, drag sliders, type and
read the screen in any app, over a USB cable, with no jailbreak.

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
| `iphantom front` | Bundle id of the app in front |
| `iphantom see` | Labelled things on screen, with their positions |
| `iphantom shot screen.png` | Screenshot |
| `iphantom tap 187 400` | Tap. Also `dtap` and `press x y seconds` |
| `iphantom swipe up` | Swipe `up`, `down`, `left` or `right` |
| `iphantom slide 100 700 250 700` | Slow drag that rests before letting go, for sliders and video bars |
| `iphantom drag x1 y1 x2 y2 hold speed` | Any other drag, speed in points per second |
| `iphantom home` | Leaves the app |
| `iphantom launch com.apple.Preferences` | Opens an app |
| `iphantom type "hola"` | Types into the focused field |

`ok` means the touch was sent. Whether it did the right thing is only known by looking
again, and the bundled skill tells agents to do that after every step.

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
skills/iphantom/       how agents should drive the phone
```

A tap goes: `iphantom` → USB (usbmux) → a socket on the phone's loopback → XCUITest →
whatever app is in front.

The runner listens on the phone's loopback address only, so nothing on the Wi-Fi can reach
it, and it works in airplane mode. On the Mac the port is open to local programs while the
runner is up, so run `iphantom down` when you're done.

## Checking the gestures

The Playground app has a slider, a video-style bar, a pager and a list that print their
own values. `check.py` runs each gesture and compares what was asked with what moved.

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

- Pinch and other two-finger gestures aren't supported
- Things without an accessibility label don't show in `see`, so the agent needs a screenshot
- The phone shows "Automation Running" while the runner is up

---

Created by [@rbayuokt](https://github.com/rbayuokt), made with ❤️ and 🎵
