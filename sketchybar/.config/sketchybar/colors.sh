#!/usr/bin/env bash

# Palette shared by sketchybarrc and every plugin: Kanagawa wave when macOS is
# dark, Modus operandi when it is light. Plugins pull this in with:
#   source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"

# Convention: the icon carries the state colour, the label stays WHITE.
# (slurm_jobs.sh / gpu_grid.sh define the same values locally as C_*.)


# ── Light / dark ──────────────────────────────────────────────────────────────
# The bar follows macOS (System Settings → Appearance). Which of the two a load
# of the bar uses is decided once, by sketchybarrc, and recorded in $THEME_FILE;
# plugins read that record instead of asking macOS themselves. That keeps every
# item on one palette in the seconds between macOS flipping and the bar
# reloading, and spares each plugin run a `defaults` call (~6ms).
# plugins/appearance.sh notices the flip and reloads.

THEME_FILE="$HOME/.cache/sketchybar-theme"

system_theme() { # -> "dark" or "light", whichever macOS shows right now
    if [ "$(defaults read -g AppleInterfaceStyle 2>/dev/null)" = Dark ]; then
        echo dark
    else
        echo light
    fi
}

# No record (sketchybarrc clears it to force this, or the script was run by
# hand outside the bar): ask macOS.
THEME=""
[ -r "$THEME_FILE" ] && read -r THEME <"$THEME_FILE"
[ -n "$THEME" ] || THEME="$(system_theme)"

if [ "$THEME" = light ]; then
    # Modus operandi, the same colours kitty's light theme uses: every one of
    # them reads at 7:1 or better on the white bar. The text roles keep their
    # dark names: WHITE is the foreground, GRAY the dimmed text.
    BAR_COLOR=0xffffffff # bg-main (bar background)
    WHITE=0xff000000     # fg-main
    GRAY=0xff595959      # fg-dim
    RED=0xffa60000       # red
    ORANGE=0xff884900    # yellow-warmer (modus has no brighter orange)
    YELLOW=0xff6f5500    # yellow
    GREEN=0xff006800     # green
    AQUA=0xff005f5f      # cyan-cooler
    BLUE=0xff0031a9      # blue
    CYAN=0xff005e8b      # cyan
    VIOLET=0xff531ab6    # magenta-cooler
    PINK=0xff7b435c      # pink
    SURFACE=0xffbdbdbd   # bg-region (popup border, keyboard selection)
else
    BAR_COLOR=0xff1f1f28 # sumiInk1 (bar background)
    WHITE=0xffdcd7ba     # fujiWhite
    GRAY=0xff727169      # fujiGray
    RED=0xffff5d62       # peachRed
    ORANGE=0xffffa066    # surimiOrange
    YELLOW=0xffe6c384    # carpYellow
    GREEN=0xff98bb6c     # springGreen
    AQUA=0xff7aa89f      # waveAqua2
    BLUE=0xff7e9cd8      # crystalBlue
    CYAN=0xff7fb4ca      # springBlue
    VIOLET=0xff957fb8    # oniViolet
    PINK=0xffd27e99      # sakuraPink
    SURFACE=0xff45475a   # popup border, keyboard selection
fi

# One colour per aerospace mode, shared by the bar item and its popup rows.
aerospace_mode_color() {
    case "$1" in
        main)    printf '%s' "$AQUA" ;;   # default mode, quiet
        resize)  printf '%s' "$ORANGE" ;;
        service) printf '%s' "$RED" ;;    # reload / flatten / close-all live here
        *)       printf '%s' "$VIOLET" ;;
    esac
}

# One row inside a popup: breathing room around the dot and the text. Shared by
# the aerospace mode menu (built in sketchybarrc) and the plugins that build
# their own rows (vpn.sh).
POPUP_ROW=(
    background.drawing=off
    padding_left=0
    padding_right=0
    icon.padding_left=10
    icon.padding_right=6
    label.padding_left=0
    label.padding_right=14
)


# ── Painters ──────────────────────────────────────────────────────────────────
# How the workspace chips and the mode item look in each state. sketchybarrc
# paints them as it creates them, so the bar comes up finished rather than
# blank-then-filled; aerospace.sh and aerospace_mode.sh repaint them on every
# change. Both go through these, so the look is defined once.
#
# Each appends `--set` arguments to the array PAINT for the caller to send in
# one `sketchybar` call (bash 3.2 has no namerefs to pass an array by name).

paint_workspaces() { # paint_workspaces <focused> <sid...>
    local focused="$1" sid
    shift
    for sid in "$@"; do
        if [ "$sid" = "$focused" ]; then
            # Focused: filled violet chip, its text in the bar colour.
            PAINT+=(--set "space.$sid" background.drawing=on
                background.color=$VIOLET label.color=$BAR_COLOR)
        else
            PAINT+=(--set "space.$sid" background.drawing=off label.color=$GRAY)
        fi
    done
}

paint_mode() { # paint_mode <item> <current mode> <mode...>
    local item="$1" current="$2" m color
    shift 2
    # The bar item is distinguished by the label colour alone -- no chip.
    PAINT+=(--set "$item" label="$current"
        label.color="$(aerospace_mode_color "$current")" background.drawing=off)
    # Popup rows: the active mode gets a filled dot and takes on its own
    # colour, the others stay a hollow dot with a plain label.
    for m in "$@"; do
        color="$(aerospace_mode_color "$m")"
        if [ "$m" = "$current" ]; then
            PAINT+=(--set "$item.$m" icon="●" icon.color="$color" label.color="$color")
        else
            PAINT+=(--set "$item.$m" icon="○" icon.color="$color" label.color=$WHITE)
        fi
    done
}
