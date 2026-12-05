#!/usr/bin/env bash

# The VPN gate: which bar items require the VPN, and whether it is up.
#
# The cluster widgets reach the cluster over the tunnel, so without it they have
# nothing to show and their SSH poll can only time out. This file owns both ends
# of that mechanism and is sourced by the plugins on either side:
#
#   vpn.sh                        writes the state and toggles the items
#   gpu_grid.sh / slurm_jobs.sh   read it and skip their poll while it is down
#
# The plugins run on their own timers, so both a push (vpn.sh toggling the
# items) and a pull (each widget checking for itself) are needed.

VPN_STATE_FILE="$HOME/.cache/sketchybar-vpn/state"
VPN_GATED_ITEMS="chevron4 gpus slurm"

# True when a Tunnelblick configuration is CONNECTED. Falls back to asking
# tunnelblickctl when the state file does not exist yet (first run after a
# reload); if Tunnelblick itself is unavailable the answer is "online", so a
# machine without it keeps working instead of silently hiding the widgets.
vpn_online() {
    if [ -r "$VPN_STATE_FILE" ]; then
        [ "$(cat "$VPN_STATE_FILE" 2>/dev/null)" = "up" ]
        return
    fi
    local tb
    tb="$(command -v tunnelblickctl || echo /opt/homebrew/bin/tunnelblickctl)"
    [ -x "$tb" ] || return 0
    "$tb" status --bytes 2>/dev/null |
        awk 'NR > 1 && NF >= 5 && $(NF-3) == "CONNECTED" { found = 1 } END { exit !found }'
}

# Publish the state and show or hide the gated items. Called by vpn.sh.
vpn_gate_set() { # $1 = up | down
    local it drawing
    mkdir -p "$(dirname "$VPN_STATE_FILE")"
    printf '%s\n' "$1" >"$VPN_STATE_FILE"
    [ "$1" = "up" ] && drawing=on || drawing=off
    for it in $VPN_GATED_ITEMS; do
        sketchybar --set "$it" drawing="$drawing" >/dev/null 2>&1
    done
}
