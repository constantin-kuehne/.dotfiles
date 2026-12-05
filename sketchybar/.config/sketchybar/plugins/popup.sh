#!/usr/bin/env bash
# popup.sh — drive the bar's popups from the keyboard.
#
#   popup.sh <item>     close whatever is open, then open <item>'s popup
#   popup.sh next|prev  move the selection within the open popup
#   popup.sh activate   run the selected row's click action
#   popup.sh close      close everything and forget the selection
#
# Bound to aerospace's "popup" binding mode (see .aerospace.toml), so the
# dropdowns are reachable without the mouse.
#
# Most popups are filled in by their own plugin when clicked -- the calendar in
# particular only builds its rows on demand -- so rather than just setting
# popup.drawing=on this runs the item's script exactly as a left click would.
#
# The selection is an index into the *actionable* rows (those with a
# click_script); headers and inert rows are skipped. It is stored as an index
# rather than a row name so it survives a plugin rebuilding its rows.
set -uo pipefail

CONFIG="${CONFIG_DIR:-$HOME/.config/sketchybar}"
PLUGINS="$CONFIG/plugins"
STATE="$HOME/.cache/sketchybar-popup"
SEL="$STATE/selection" # "<item> <index>"
KBD="$STATE/keyboard"  # present while a popup is open from the keyboard, so
                       # the plugins do not close it on a stray mouse move

PALETTE="$CONFIG/colors.sh"
[ -f "$PALETTE" ] && . "$PALETTE"
C_SELECT="${SURFACE:-0xff45475a}" # same surface tone as the popup border

# Every item that owns a popup, and the plugin behind it.
ITEMS="clock vpn gpus slurm mode"

mkdir -p "$STATE"

# ---- inspecting a popup --------------------------------------------------

# The rows of $1's popup, in the order they are drawn.
rows_of() {
	sketchybar --query "$1" 2>/dev/null |
		awk '/"items"/ { f = 1; next } f && /\]/ { exit } f {
			gsub(/[",]/, ""); gsub(/^[ \t]+/, ""); if ($0 != "") print }'
}

# A row's click action, empty when it has none.
click_of() {
	local cs
	cs="$(sketchybar --query "$1" 2>/dev/null |
		sed -n 's/^[[:space:]]*"click_script": "//p' | sed 's/",$//')"
	[ "$cs" = "(null)" ] && cs=""
	printf '%s' "$cs"
}

# Only the rows that actually do something when clicked.
actionable_of() {
	local r
	for r in $(rows_of "$1"); do
		[ -n "$(click_of "$r")" ] && printf '%s\n' "$r"
	done
}

# ---- selection -----------------------------------------------------------

paint() { # paint <item> <index>: highlight one actionable row, clear the rest
	local item="$1" want="$2" i=0 r args=()
	for r in $(actionable_of "$item"); do
		if [ "$i" = "$want" ]; then
			args+=(--set "$r" background.drawing=on background.color="$C_SELECT"
				background.corner_radius=3 background.height=20)
		else
			args+=(--set "$r" background.drawing=off)
		fi
		i=$((i + 1))
	done
	[ ${#args[@]} -gt 0 ] && sketchybar "${args[@]}" >/dev/null 2>&1
	printf '%s %s\n' "$item" "$want" >"$SEL"
}

move() { # move <+1|-1>
	local item idx count
	[ -s "$SEL" ] || return 0
	IFS=' ' read -r item idx <"$SEL"
	count="$(actionable_of "$item" | grep -c .)"
	[ "$count" -gt 0 ] || return 0
	idx=$(((idx + $1 + count) % count)) # wraps at both ends
	paint "$item" "$idx"
}

close_all() {
	local args=() it
	for it in $ITEMS; do args+=(--set "$it" popup.drawing=off); done
	sketchybar "${args[@]}" >/dev/null 2>&1
	: >"$SEL"
	rm -f "$KBD"
}

# Run an item's plugin as a left click, which builds its rows and toggles the
# popup. Everything is closed first, so a toggle always lands on "open".
click() { # click <item> <script>
	NAME="$1" SENDER=mouse.clicked BUTTON=left CONFIG_DIR="$CONFIG" \
		"$PLUGINS/$2" >/dev/null 2>&1
}

open_popup() { # open_popup <item> <script>
	close_all
	if [ -n "${2:-}" ]; then
		click "$1" "$2"
	else
		sketchybar --set "$1" popup.drawing=on >/dev/null 2>&1
	fi
	: >"$KBD"    # mouse-exit no longer closes it; esc or enter do
	paint "$1" 0 # start on the first actionable row
}

# ---- entry point ---------------------------------------------------------

case "${1:-close}" in
close) close_all ;;
clock) open_popup clock clock.sh ;;
vpn) open_popup vpn vpn.sh ;;
gpus) open_popup gpus gpu_grid.sh ;;
slurm) open_popup slurm slurm_jobs.sh ;;
mode) open_popup mode "" ;; # rows are static, built in sketchybarrc
next) move 1 ;;
prev) move -1 ;;
activate)
	[ -s "$SEL" ] || exit 0
	IFS=' ' read -r item idx <"$SEL"
	row="$(actionable_of "$item" | sed -n "$((idx + 1))p")"
	[ -n "$row" ] || exit 0
	action="$(click_of "$row")"
	[ -n "$action" ] || exit 0
	: >"$SEL"
	rm -f "$KBD"
	bash -c "$action"
	;;
*)
	printf 'usage: popup.sh [%s|next|prev|activate|close]\n' "${ITEMS// /|}" >&2
	exit 1
	;;
esac
