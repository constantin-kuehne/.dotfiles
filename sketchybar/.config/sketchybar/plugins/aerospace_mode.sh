#!/usr/bin/env bash

# make sure it's executable with:
# chmod +x ~/.config/sketchybar/plugins/aerospace.sh

source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"

# Nothing to drive when invoked outside of sketchybar (e.g. from a shell).
[ -n "${NAME:-}" ] || exit 0

# The mode only ever changes on aerospace_mode_change, but the item is also
# subscribed to the mouse events that drive its popup. Repainting six items and
# shelling out to aerospace twice for those is wasted work, so they are handled
# here and nowhere else.
case "${SENDER:-}" in
mouse.exited.global)
    # left open on purpose from the keyboard; esc closes it
    [ -f "$HOME/.cache/sketchybar-popup/keyboard" ] && exit 0
    sketchybar --set "$NAME" popup.drawing=off >/dev/null 2>&1
    exit 0
    ;;
mouse.clicked)
    # click_script already toggles the popup; nothing to repaint.
    exit 0
    ;;
esac

# The bar item and its popup rows, in one call (see paint_mode in colors.sh).
PAINT=()
paint_mode "$NAME" "$(aerospace list-modes --current)" $(aerospace list-modes)
sketchybar "${PAINT[@]}" >/dev/null 2>&1
