# iphantom, for agents

## Setup

1. Run `./install.sh`. It installs the missing tools, links `iphantom` into `~/.local/bin`,
   adds the skill and ends with `iphantom doctor`.
2. Fix what `doctor` lists as MISSING, then run `iphantom doctor` again. Lines marked AGENT
   are yours. Lines marked USER need the person: give them that one step in plain words and
   wait. Never ask for their Apple ID password or passcode.
3. Run `iphantom up`. The first run builds and installs the runner. If it says the iPhone
   does not trust the certificate, pass that step on and wait: every retry shows a popup.
4. Prove it: `iphantom size`, then `iphantom see`. Tell the user it is ready and that they
   can now ask in their own words, for example "open Settings and scroll to the bottom".

How to drive the phone: [skills/iphantom/SKILL.md](skills/iphantom/SKILL.md).

## Changing the code

`iphantom` is the Mac side, `runner/` the phone side (`Touch.m` plays the fingers), `mac/touchmarks.swift`
the overlay. After a change to the runner: `iphantom down && iphantom up`, then
`iphantom playground && ./check.py && iphantom playground remove`.
