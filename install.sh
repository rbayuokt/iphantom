#!/bin/sh
# Installs what iphantom needs, puts it on the PATH and gives the skill to the agents found on this Mac. Safe to run again.
set -e
cd "$(dirname "$0")"
ROOT=$(pwd)
command -v brew >/dev/null || { echo "USER: install Homebrew first, https://brew.sh"; exit 1; }
command -v xcodegen >/dev/null || brew install xcodegen
if ! command -v pymobiledevice3 >/dev/null; then
  command -v pipx >/dev/null || brew install pipx
  pipx install pymobiledevice3
fi
BIN="$HOME/.local/bin"
mkdir -p "$BIN"
ln -sf "$ROOT/iphantom" "$BIN/iphantom"
for agent in .claude .codex; do
  [ -d "$HOME/$agent" ] || continue
  mkdir -p "$HOME/$agent/skills"
  ln -sfn "$ROOT/skills/iphantom" "$HOME/$agent/skills/iphantom"
  echo "skill added to ~/$agent/skills"
done
case ":$PATH:" in *":$BIN:"*) ;; *) echo "AGENT: $BIN is not on the PATH, call $BIN/iphantom or add it" ;; esac
PATH="$BIN:$PATH" ./iphantom doctor
