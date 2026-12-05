#!/usr/bin/env bash
# clock.sh — date and time in the bar.
#
# Clicking opens a month grid; that popup is built by calendar.sh, which owns
# all of the grid's layout arithmetic.
set -uo pipefail

NAME="${NAME:-clock}"
CONFIG="${CONFIG_DIR:-$HOME/.config/sketchybar}"

PALETTE="$CONFIG/colors.sh"
[ -f "$PALETTE" ] && . "$PALETTE"
C_TEXT="${WHITE:-0xffdcd7ba}"

case "${SENDER:-routine}" in
mouse.clicked)
	# Rebuilt on demand rather than on the 10s tick: the rows only matter once
	# the popup opens, and a reload destroys them behind our back, so caching
	# them would just risk showing an empty popup.
	"$CONFIG/plugins/calendar.sh" "$NAME"
	sketchybar --set "$NAME" popup.drawing=toggle >/dev/null 2>&1
	;;
mouse.exited.global)
	# left open on purpose from the keyboard; esc closes it
	[ -f "$HOME/.cache/sketchybar-popup/keyboard" ] && exit 0
	sketchybar --set "$NAME" popup.drawing=off >/dev/null 2>&1
	;;
*)
	sketchybar --set "$NAME" label="$(date '+%Y-%m-%d %H:%M')" label.color="$C_TEXT"
	;;
esac
