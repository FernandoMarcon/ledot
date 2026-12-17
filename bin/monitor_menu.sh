#!/bin/bash
# Pick a monitor layout from a rofi menu built from whatever is connected
# (laptop panel or not, any number of outputs). Applied at runtime via
# `hyprctl eval`; a config reload goes back to modules/monitors.lua defaults.
#
# Usage:
#   monitor_menu.sh                  rofi menu
#   monitor_menu.sh all              every output on, side by side
#   monitor_menu.sh only NAME        only NAME on
#   monitor_menu.sh pair A B h|v     A left of B (h) or above B (v), others off
#   monitor_menu.sh mirror SRC       every other output shows SRC
#   monitor_menu.sh list             print the menu entries (no rofi)
#
# Testing: MONITORS_JSON=file (fake `hyprctl monitors all -j`) and DRY_RUN=1
# (print the Lua instead of running it).

set -euo pipefail

THEME="$HOME/.config/rofi/type-2/style-15.rasi"
CACHE="${XDG_RUNTIME_DIR:-/tmp}/monitor_menu"   # last mode seen per output
mkdir -p "$CACHE"

notify() { notify-send -a "Monitors" "Monitors" "$1" 2>/dev/null || echo "$1" >&2; }

refresh() {
    if [[ -n "${MONITORS_JSON:-}" ]]; then mons="$(<"$MONITORS_JSON")"
    else mons="$(hyprctl monitors all -j)"; fi
    mons="$(jq '[.[] | select(.name != "FALLBACK")]' <<<"$mons")"
}
refresh

# Remember each enabled output's mode so re-enabling keeps it (some panels
# need a non-preferred mode, e.g. the Dell 2007FP behind its VGA adapter).
# Keyed by EDID description, so another screen on the same port starts fresh.
cache_key() {
    jq -r --arg n "$1" '.[] | select(.name == $n) | (.description // .name) | gsub("[^A-Za-z0-9._-]"; "_")' <<<"$mons"
}
if [[ -z "${DRY_RUN:-}" ]]; then
    while read -r name mode; do echo "$mode" > "$CACHE/$(cache_key "$name")"; done < <(
        jq -r '.[] | select(.disabled | not) | "\(.name) \(.width)x\(.height)@\(.refreshRate)"' <<<"$mons")
fi

is_laptop() { [[ "$1" =~ ^(eDP|LVDS|DSI) ]]; }

# Externals left to right (current position), laptop panel(s) last
mapfile -t outputs < <(jq -r '
    sort_by((.name | test("^(eDP|LVDS|DSI)")), .x, .y) | .[].name' <<<"$mons")

if (( ${#outputs[@]} == 0 )); then
    notify "No outputs connected"
    exit 1
fi

label() {
    if is_laptop "$1"; then echo "Laptop"
    else echo "$1 ($(jq -r --arg n "$1" '.[] | select(.name == $n) | .model' <<<"$mons"))"; fi
}

lua() {
    if [[ -n "${DRY_RUN:-}" ]]; then echo "$1"; else hyprctl eval "$1" > /dev/null; fi
}

# enable <name> [position] [mirror-of]: turn on with its cached mode (or
# preferred). Rules merge, so mirror is always set ("" = stop mirroring).
enable() {
    local mode="preferred" scale key
    key="$CACHE/$(cache_key "$1")"
    [[ -f "$key" ]] && mode="$(<"$key")"
    scale="$(jq -r --arg n "$1" '.[] | select(.name == $n) | .scale' <<<"$mons")"
    lua "hl.monitor({ output = \"$1\", disabled = false, mode = \"$mode\", position = \"${2:-auto}\", scale = \"$scale\", mirror = \"${3:-}\" })"
}

disable() { lua "hl.monitor({ output = \"$1\", disabled = true })"; }

# Logical size (after scale): prints "W H"
size() {
    jq -r --arg n "$1" \
        '.[] | select(.name == $n) | "\((.width / .scale) | round) \((.height / .scale) | round)"' <<<"$mons"
}

# arrange <h|v> <name>...: listed outputs on, in order left->right (h, tops
# aligned) or top->bottom (v, centred); every other output off. Turn on
# before turning off, so there is always a screen.
arrange() {
    local dir="$1"; shift
    local n o w h maxw=0 pos=0
    for n in "$@"; do enable "$n"; done
    for o in "${outputs[@]}"; do
        [[ " $* " == *" $o "* ]] || disable "$o"
    done
    [[ -z "${DRY_RUN:-}" ]] && sleep 0.5
    refresh
    for n in "$@"; do read -r w h < <(size "$n"); (( w > maxw )) && maxw=$w; done
    for n in "$@"; do
        read -r w h < <(size "$n")
        if [[ "$dir" == h ]]; then enable "$n" "${pos}x0"
        else enable "$n" "$(( (maxw - w) / 2 ))x${pos}"; fi
        [[ "$dir" == h ]] && pos=$(( pos + w )) || pos=$(( pos + h ))
    done
}

# mirror <src>: src on at 0x0, every other output mirrors it
mirror() {
    local o
    enable "$1" "0x0"
    for o in "${outputs[@]}"; do
        [[ "$o" == "$1" ]] || enable "$o" "auto" "$1"
    done
}

# ---- menu: labels[i] runs actions[i] ----
labels=(); actions=()
add() { labels+=("$1"); actions+=("$2"); }

(( ${#outputs[@]} >= 3 )) && add "󰍺  All side by side" "all"
for o in "${outputs[@]}"; do
    is_laptop "$o" && icon="󰌢" || icon="󰍹"
    add "$icon  $(label "$o") only" "only $o"
done
for (( i = 0; i < ${#outputs[@]}; i++ )); do
    for (( j = i + 1; j < ${#outputs[@]}; j++ )); do
        a="${outputs[i]}"; b="${outputs[j]}"; la="$(label "$a")"; lb="$(label "$b")"
        add "󰍺  (L) $la | $lb (R)" "pair $a $b h"
        add "󰍺  (L) $lb | $la (R)" "pair $b $a h"
        add "󰍺  (U) $la / $lb (D)" "pair $a $b v"
        add "󰍺  (U) $lb / $la (D)" "pair $b $a v"
    done
done
if (( ${#outputs[@]} >= 2 )); then
    for o in "${outputs[@]}"; do
        if (( ${#outputs[@]} == 2 )); then
            for t in "${outputs[@]}"; do [[ "$t" == "$o" ]] || others="$(label "$t")"; done
        else
            others="all others"
        fi
        add "󰹑  Mirror $(label "$o") → $others" "mirror $o"
    done
fi

# The launcher theme is an icon grid that cuts long text: one-column list.
# rofi 2.0 here always draws one row fewer than `lines`, hence the +1.
LIST_STYLE="
    configuration { show-icons: false; }
    window   { width: 640px; }
    listview { columns: 1; lines: $(( ${#labels[@]} < 15 ? ${#labels[@]} + 1 : 16 )); padding: 10px; fixed-height: true; }
    element  { orientation: horizontal; padding: 8px 14px; spacing: 0px; }
    element-text { horizontal-align: 0; }
"

if (( $# == 0 )); then
    pkill -x rofi && exit 0
    idx="$(printf '%s\n' "${labels[@]}" |
        rofi -dmenu -i -format i -p "Monitors" -theme "$THEME" -theme-str "$LIST_STYLE")" || exit 0
    [[ -n "$idx" ]] || exit 0
    read -ra args <<<"${actions[idx]}"
    set -- "${args[@]}"
fi

case "$1" in
    list) for i in "${!labels[@]}"; do printf '%-50s -> %s\n' "${labels[i]}" "${actions[i]}"; done; exit 0 ;;
    all)  arrange h "${outputs[@]}" ;;
    only) arrange h "$2" ;;
    pair) arrange "$4" "$2" "$3" ;;
    mirror) mirror "$2" ;;
    *)    echo "unknown action: $1" >&2; exit 1 ;;
esac

# Re-run the workspace layout from modules/monitors.lua
lua "if relayout_workspaces then relayout_workspaces() end"
