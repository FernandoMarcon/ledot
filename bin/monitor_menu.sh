#!/bin/bash
# Pick a monitor layout (laptop panel + one external) from a rofi menu.
# Applied at runtime via `hyprctl eval`; a config reload goes back to
# modules/monitors.lua defaults. Usage: monitor_menu.sh [choice-number]

set -euo pipefail

THEME="$HOME/.config/rofi/type-2/style-15.rasi"
CACHE="${XDG_RUNTIME_DIR:-/tmp}/monitor_menu"   # last mode seen per monitor
mkdir -p "$CACHE"

notify() { notify-send -a "Monitors" "Monitors" "$1" 2>/dev/null || echo "$1" >&2; }

mons="$(hyprctl monitors all -j)"
laptop="$(jq -r '[.[] | select(.name | test("^(eDP|LVDS)"))][0].name // empty' <<<"$mons")"
external="$(jq -r '[.[] | select(.name | test("^(eDP|LVDS)") | not)][0].name // empty' <<<"$mons")"

# Remember each enabled monitor's mode so re-enabling keeps it (some panels
# need a non-preferred mode, e.g. the Dell 2007FP behind its VGA adapter).
jq -r '.[] | select(.disabled | not) | "\(.name) \(.width)x\(.height)@\(.refreshRate)"' <<<"$mons" |
    while read -r name mode; do echo "$mode" > "$CACHE/$name"; done

if [[ -z "$laptop" || -z "$external" ]]; then
    notify "Need a laptop panel and an external monitor (found: ${laptop:-none} / ${external:-none})"
    exit 1
fi

options=(
    "󰌢  Laptop only"
    "󰍹  External only ($external)"
    "󰍺  (L) External | Laptop (R)"
    "󰍺  (L) Laptop | External (R)"
    "󰍺  (U) Laptop / External (D)"
    "󰍺  (U) External / Laptop (D)"
)

if [[ -n "${1:-}" ]]; then
    idx="$1"
else
    pkill -x rofi && exit 0
    idx="$(printf '%s\n' "${options[@]}" |
        rofi -dmenu -i -format i -p "Monitors" -theme "$THEME")" || exit 0
fi

lua() { hyprctl eval "$1" > /dev/null; }

# enable <name> [position]: turn on with its cached mode (or preferred)
enable() {
    local mode="preferred" scale
    [[ -f "$CACHE/$1" ]] && mode="$(<"$CACHE/$1")"
    scale="$(jq -r --arg n "$1" '.[] | select(.name == $n) | .scale' <<<"$mons")"
    lua "hl.monitor({ output = \"$1\", disabled = false, mode = \"$mode\", position = \"${2:-auto}\", scale = \"$scale\" })"
}

disable() { lua "hl.monitor({ output = \"$1\", disabled = true })"; }

place() { enable "$1" "$2x$3"; }   # place <name> <x> <y>

# Logical size (after scale) of an enabled monitor: prints "W H"
size() {
    hyprctl monitors -j | jq -r --arg n "$1" \
        '.[] | select(.name == $n) | "\((.width / .scale) | round) \((.height / .scale) | round)"'
}

# both <first> <second> <h|v>: first goes left/up, second right/down
both() {
    enable "$1"; enable "$2"
    sleep 0.5
    read -r w1 h1 < <(size "$1")
    read -r w2 h2 < <(size "$2")
    place "$1" 0 0
    if [[ "$3" == h ]]; then
        place "$2" "$w1" 0
    else
        place "$2" $(( (w1 - w2) / 2 )) "$h1"
    fi
}

case "$idx" in
    0) enable "$laptop";   disable "$external" ;;
    1) enable "$external"; disable "$laptop" ;;
    2) both "$external" "$laptop" h ;;
    3) both "$laptop" "$external" h ;;
    4) both "$laptop" "$external" v ;;
    5) both "$external" "$laptop" v ;;
    *) exit 1 ;;
esac

# Re-run the workspace layout from modules/monitors.lua
lua "if relayout_workspaces then relayout_workspaces() end"
