#!/usr/bin/env bash
# vpn.sh — SketchyBar plugin: Tunnelblick VPN status.
#
# The bar label shows the connected configuration (or "off"); clicking opens a
# popup with one row per Tunnelblick config — click a row to connect or
# disconnect it. Right-click forces a refresh.
#
# `tunnelblickctl status --bytes` is used rather than the human-readable form so
# TX/RX stay single tokens: the fixed trailing columns can then be read from the
# right and a config name containing spaces still parses. It is a local call
# (~0.3s), so unlike the slurm/gpu widgets no cache or background poll is needed.
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

NAME="${NAME:-vpn}"
STATE="$HOME/.cache/sketchybar-vpn"
ITEMS="$STATE/vpn.items" # popup rows created by the last render, to remove

CONNECTED_ICON="󱠽"
DISCONNECTED_ICON="󱠾"

# Colours come from the bar's shared palette when it has one; the fallbacks are
# the same kanagawa values, so the plugin also works in a bare config.
PALETTE="${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
[ -f "$PALETTE" ] && . "$PALETTE"
C_TEXT="${WHITE:-0xffdcd7ba}"
C_UP="${GREEN:-0xff98bb6c}"    # connected
C_WAIT="${YELLOW:-0xffe6c384}" # connecting / authenticating / reconnecting
C_DIM="${GRAY:-0xff727169}"    # disconnected
C_ERR="${RED:-0xffff5d62}"     # tunnelblickctl missing
[ -n "${POPUP_ROW+x}" ] || POPUP_ROW=(background.drawing=off)

# Which items depend on the VPN, and how the state is published.
VPN_GATE="${CONFIG_DIR:-$HOME/.config/sketchybar}/vpn_gate.sh"
[ -f "$VPN_GATE" ] && . "$VPN_GATE"
declare -F vpn_gate_set >/dev/null || vpn_gate_set() { :; }

TUNNELBLICKCTL="${TUNNELBLICKCTL:-$(command -v tunnelblickctl || echo /opt/homebrew/bin/tunnelblickctl)}"

mkdir -p "$STATE"

# ---- data ----------------------------------------------------------------

# status → "name \t state \t tx \t rx", one line per configuration.
# Columns are NAME STATE AUTOCONNECT TX RX; everything left of the last four
# fields is the name.
configs_tsv() {
	"$TUNNELBLICKCTL" status --bytes 2>/dev/null | awk 'NR > 1 && NF >= 5 {
    name = ""
    for (i = 1; i <= NF - 4; i++) name = name (i > 1 ? " " : "") $i
    printf "%s\t%s\t%s\t%s\n", name, $(NF-3), $(NF-1), $NF
  }'
}

human() { # bytes → "1.54 GiB"
	awk -v b="$1" 'BEGIN {
    split("B KiB MiB GiB TiB", u, " ")
    i = 1
    while (b >= 1024 && i < 5) { b /= 1024; i++ }
    printf (i == 1 ? "%d %s" : "%.1f %s"), b, u[i]
  }'
}

shquote() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# The item sizes itself to its label. Very long configuration names are still
# cut off, so a single one cannot push the rest of the bar off-screen -- this is
# the ceiling, not a fixed width. Override with $VPN_LABEL_CHARS.
LABEL_CHARS="${VPN_LABEL_CHARS:-40}"

fit() { # truncate a label to LABEL_CHARS characters, marking the cut with "…"
	local s="$1"
	if [ "${#s}" -gt "$LABEL_CHARS" ]; then
		printf '%s…' "${s:0:$((LABEL_CHARS - 1))}"
	else
		printf '%s' "$s"
	fi
}

# True while this item's popup is on screen. Rebuilding rows underneath an open
# popup makes it flicker and throws away any keyboard selection painted on a
# row, so the rows are left alone until it closes.
popup_open() {
	[ "$(sketchybar --query "$NAME" 2>/dev/null |
		awk '/"popup"/ { p = 1 } p && /"drawing"/ {
			gsub(/[",]/, ""); print $2; exit }')" = "on" ]
}

# ---- rendering -----------------------------------------------------------

render() {
	local args=() row_names=() n=0 connected="" pending="" table
	local cname cstate tx rx dot color label_color line action
	# $1: 1 to (re)build the popup rows, 0 for the bar item alone.
	#
	# The rows used to be rebuilt on every tick, which meant three items going
	# through --remove/--add four times a minute -- a bar-wide re-layout each
	# time -- for a popup that is closed and a state that changes twice a day.
	# They are built on the way open instead (see the entry point below), so the
	# routine tick now only touches this item's icon and label.
	local rows="${1:-0}"

	# tear down the popup rows of the previous render
	if [ "$rows" = 1 ]; then
		if [ -s "$ITEMS" ]; then
			while read -r t; do [ -n "$t" ] && args+=(--remove "$t"); done <"$ITEMS"
		fi
		: >"$ITEMS"
	fi

	if [ ! -x "$TUNNELBLICKCTL" ]; then
		# VPN state is unknowable without tunnelblickctl -- leave the cluster
		# widgets alone rather than hiding them on a guess.
		vpn_gate_set up
		sketchybar --set "$NAME" icon="$DISCONNECTED_ICON" icon.color="$C_ERR" \
			label="n/a" label.color="$C_TEXT" label.width=dynamic >/dev/null 2>&1
		: >"$ITEMS"
		return 0
	fi

	table="$(configs_tsv)"

	[ "$rows" = 1 ] && args+=(--add item "$NAME.head" popup."$NAME"
		--set "$NAME.head" icon="" click_script="" "${POPUP_ROW[@]}"
		label="tunnelblick · $(date +%H:%M)" label.color="$C_DIM")
	[ "$rows" = 1 ] && row_names+=("$NAME.head")

	while IFS=$'\t' read -r cname cstate tx rx; do
		[ -n "$cname" ] || continue
		case "$cstate" in
		CONNECTED)
			dot="●"
			color="$C_UP"
			label_color="$C_TEXT"
			connected="${connected:+$connected, }$cname"
			line="$(printf '%-16.16s %-12s ↓ %-9s ↑ %s' \
				"$cname" "connected" "$(human "$rx")" "$(human "$tx")")"
			action="disconnect"
			;;
		EXITING)
			dot="○"
			color="$C_DIM"
			label_color="$C_DIM"
			line="$(printf '%-16.16s %-12s' "$cname" "disconnected")"
			action="connect"
			;;
		*)
			dot="◍"
			color="$C_WAIT"
			label_color="$C_TEXT"
			pending="${pending:+$pending, }$cname"
			line="$(printf '%-16.16s %-12s' "$cname" "$(printf '%s' "$cstate" | tr 'A-Z_' 'a-z ')")"
			action="disconnect"
			;;
		esac

		[ "$rows" = 1 ] || continue
		n=$((n + 1))
		args+=(--add item "$NAME.row.$n" popup."$NAME"
			--set "$NAME.row.$n" icon="$dot" icon.color="$color" "${POPUP_ROW[@]}"
			label="$line" label.color="$label_color"
			click_script="$TUNNELBLICKCTL $action $(shquote "$cname") >/dev/null 2>&1; sketchybar --set $NAME popup.drawing=off; { sleep 2; sketchybar --trigger vpn_change; } >/dev/null 2>&1 &")
		row_names+=("$NAME.row.$n")
	done <<<"$table"

	local label icon icon_color
	if [ -n "$connected" ]; then
		label="$connected"
		icon="$CONNECTED_ICON"
		icon_color="$C_UP"
	elif [ -n "$pending" ]; then
		label="${pending}…"
		icon="$DISCONNECTED_ICON" # no tunnel yet -- the colour marks the attempt
		icon_color="$C_WAIT"
	else
		label="off"
		icon="$DISCONNECTED_ICON"
		icon_color="$C_DIM"
	fi

	# Only a finished connection gives a route to the cluster; a half-open one
	# does not.
	[ -n "$connected" ] && vpn_gate_set up || vpn_gate_set down

	args+=(--set "$NAME" icon="$icon" icon.color="$icon_color"
		label="$(fit "$label")" label.color="$C_TEXT" label.width=dynamic)
	sketchybar "${args[@]}" >/dev/null 2>&1
	[ "$rows" = 1 ] && printf '%s\n' "${row_names[@]}" >"$ITEMS"
	return 0
}

# ---- entry point ---------------------------------------------------------

# Rebuild the rows unless the popup is on screen: churning items underneath an
# open popup makes it flicker and throws away the row popup.sh has painted as
# the keyboard selection.
render_rows() {
	if popup_open; then render 0; else render 1; fi
}

case "${SENDER:-routine}" in
mouse.clicked)
	if [ "${BUTTON:-left}" = "right" ]; then
		render_rows
	elif popup_open; then
		# Closing: no reason to shell out to tunnelblickctl on the way down.
		sketchybar --set "$NAME" popup.drawing=off >/dev/null 2>&1
	else
		# Opening: this is where the rows get built, the way clock.sh builds
		# its calendar on click. Costs the ~0.3s tunnelblickctl call once per
		# open rather than four times a minute forever.
		render 1
		sketchybar --set "$NAME" popup.drawing=on >/dev/null 2>&1
	fi
	;;
mouse.exited.global)
	# left open on purpose from the keyboard; esc closes it
	[ -f "$HOME/.cache/sketchybar-popup/keyboard" ] && exit 0
	sketchybar --set "$NAME" popup.drawing=off >/dev/null 2>&1
	;;
*)
	render
	;;
esac
