#!/usr/bin/env bash
# appearance.sh — keep the bar on the same side, light or dark, as macOS.
#
# This item draws nothing. On each tick it compares what macOS shows now with
# the theme this load of the bar was built with ($THEME, recorded by
# sketchybarrc -- see "Light / dark" in colors.sh). When they differ it reloads
# the bar, and sketchybarrc rebuilds every item from the other palette. Nothing
# finer-grained would do: the bar colour, the item defaults and the chevrons
# are all set once in sketchybarrc, not by any plugin.
#
# Why poll rather than listen: macOS announces the switch with the distributed
# notification AppleInterfaceThemeChangedNotification, and sketchybar can bind
# an event to it -- but an observer bound that way survives a reload, and the
# next load registers another (see Events in sketchybarrc). Since this script's
# whole job is to reload, each switch would add an observer, and the switch
# after that would reload the bar once per observer. A tick costs ~9ms, one
# `defaults read`.
#
# No loop is possible: the reload re-pins $THEME to what macOS shows, so the
# first tick of the new load already agrees and exits.
set -uo pipefail

source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"

[ "$(system_theme)" = "$THEME" ] && exit 0

sketchybar --reload
