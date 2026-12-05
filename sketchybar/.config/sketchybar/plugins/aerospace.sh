#!/usr/bin/env bash
# aerospace.sh — paint the workspace chips: the focused one as a filled chip,
# the rest dimmed (the look itself is paint_workspaces in colors.sh).
#
#   aerospace.sh <sid...>     the chips to paint, as listed by sketchybarrc
#
# Driven by the invisible `spaces` item rather than by each chip, so a
# workspace switch costs one process and one `sketchybar` call -- one redraw --
# instead of one of each per chip, which repainted the chips one by one.

source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"

[ "$#" -gt 0 ] || exit 0

# $FOCUSED_WORKSPACE is only set when aerospace's exec-on-workspace-change hook
# fires the trigger. Every other invocation -- `sketchybar --update` at startup,
# and the same call after a wake -- arrives without it, and comparing against an
# empty string would dim every chip at once. Ask aerospace directly in that
# case: it costs ~20ms, but only on the paths that would otherwise be wrong.
focused="${FOCUSED_WORKSPACE:-$(aerospace list-workspaces --focused 2>/dev/null)}"

PAINT=()
paint_workspaces "$focused" "$@"
sketchybar "${PAINT[@]}"
