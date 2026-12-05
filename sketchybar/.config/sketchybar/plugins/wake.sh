#!/usr/bin/env bash
# wake.sh — repaint the bar after a sleep/wake or a display reconfiguration.
#
# Most items only redraw when something they subscribe to happens, so after a
# wake the event-driven ones (workspaces, front_app, mode, volume) still show
# whatever was true when the lid closed. Worse, a display change can leave the
# bar window itself sized to a screen that is no longer there, which is what a
# bar that "does not render at all" after wake actually is.
#
# This item draws nothing. It exists purely to own those two events:
#
#   system_woke     the lid opened / the machine came back from sleep
#   display_change  a monitor was attached, detached or resized
#
# Screen lock is deliberately not among them. The session survives a lock, and
# nothing can change behind the login window, so there is nothing to repaint --
# repainting anyway just makes the bar visibly disappear and rebuild.
#
# `sketchybar --update` runs every item's script, which is exactly what is
# wanted here and exactly what a plugin must never do unconditionally -- the
# update would run this script again and recurse. The SENDER guard below is what
# makes it safe: an update arrives as "forced", not as one of the two events, so
# the second pass exits before reaching the update.
set -uo pipefail

case "${SENDER:-}" in
system_woke | display_change) ;;
*) exit 0 ;;
esac


# --- coalesce a burst into one repaint -------------------------------------
# A single return from lock posts display_change and system_woke together, and
# both land here within a millisecond of each other -- two full --update passes
# for one event. Anything that re-asserts bar properties makes sketchybar post
# those events again, so a handler that touches the bar can also feed itself.
#
# Debouncing on a timestamp would not be enough: the duplicates land in the same
# millisecond, so every one of them would read the same stale time and pass.
# mkdir is atomic, so exactly one of a simultaneous burst creates the directory
# and the rest exit here.
COALESCE=3
LOCKDIR="$HOME/.cache/sketchybar-wake.lock"

# A run that died before releasing must not wedge this forever.
if [ -d "$LOCKDIR" ]; then
	age=$(($(date +%s) - $(stat -f %m "$LOCKDIR" 2>/dev/null || echo 0)))
	[ "$age" -ge "$COALESCE" ] && rmdir "$LOCKDIR" 2>/dev/null
fi

mkdir "$LOCKDIR" 2>/dev/null || exit 0

# Held for the whole window so the burst is swallowed, then released.
{ sleep "$COALESCE" && rmdir "$LOCKDIR" 2>/dev/null; } >/dev/null 2>&1 &

# Deliberately NOT re-asserting the bar geometry here.
#
# `sketchybar --bar height=… y_offset=… hidden=off` makes sketchybar rebuild the
# bar window, and that rebuild is visible: the bar vanishes and comes back. It
# was speculation that a wake might leave the window laid out for a display that
# is gone -- there was never evidence of it.
#
# What there IS evidence of: macOS posts display_change (and system_woke) every
# time the screen unlocks. So that line ran on every single unlock and tore the
# bar down and rebuilt it for nothing. Repainting the items is all that is
# wanted; it does not touch the window.
#
# Popup rows are left alone: they are rebuilt when a popup is next opened.
sketchybar --update >/dev/null 2>&1
