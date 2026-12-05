#!/usr/bin/env bash
# calendar.sh — builds a month-grid popup for a sketchybar item (Monday first),
# followed by the upcoming events read from Apple Calendar.
#
#   Usage: calendar.sh <item>      rebuilds <item>'s popup rows
#
# Driven by clock.sh when the clock is clicked.
#
#         August 2026
#    Mo Tu We Th Fr Sa Su
#    10 11 12 13 14 15 16
#                   ^^ today, drawn in its own colour (see add_today_row)
#    ──────────────────────────────────
#    Thu 20.08.
#    17:00  GBA-Treffen
#
# The grid half needs no permissions, but the event half reads your calendar
# through icalBuddy and so depends on which app launched sketchybar -- see the
# header of meeting.sh. When access is denied the section says so rather than
# rendering as an empty week.
#
# Two sketchybar behaviours shape the implementation:
#
#  1. A label is sized by measuring the drawn string, and that measurement is
#     content-dependent -- runs of spaces barely count. A column-aligned row is
#     mostly spaces, so it is measured ~2 characters short and its tail gets
#     clipped. Every row therefore pins label.width instead of being measured.
#
#  2. Leading and trailing whitespace is stripped outright (ordinary space,
#     NBSP and figure space all measure identically to no padding at all). A row
#     starting with blank cells would be drawn flush left, and since rows begin
#     with different numbers of blanks the columns would not line up at all.
#     Each row therefore has its leading run removed and is pushed right by
#     exactly the same number of character advances via label.padding_left.
#
#     Note that label.width is the label's *total* footprint and the padding
#     sits inside it -- it is not added on top. Subtracting the padding from the
#     width pushes the text straight out of its own box and the row vanishes.
set -uo pipefail
# icalBuddy lives in the homebrew prefix, which is not on the bare PATH
# sketchybar hands a plugin; the locale keeps titles from being cut mid-umlaut.
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
export LANG="${LANG:-en_US.UTF-8}"

ITEM="${1:-clock}"
STATE="$HOME/.cache/sketchybar-calendar"
ITEMS="$STATE/rows.items" # popup rows created by the last build, to remove

PALETTE="${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
[ -f "$PALETTE" ] && . "$PALETTE"
C_TEXT="${WHITE:-0xffdcd7ba}"
C_DIM="${GRAY:-0xff727169}"
C_ACCENT="${BLUE:-0xff7e9cd8}"
C_TODAY="${ORANGE:-0xffffa066}" # today's number
C_TIME="${VIOLET:-0xff957fb8}"  # an event's start time
C_ERR="${ORANGE:-0xffffa066}"   # icalBuddy missing or access denied
[ -n "${POPUP_ROW+x}" ] || POPUP_ROW=(background.drawing=off)

# Seven 2-character cells, each preceded by a separator, plus a trailing one.
GRID_COLS=22
# Event titles need more room than the grid does, and with popup.align=right the
# widest row decides where every other row starts. So the popup has one width:
# rows are all pinned to POPUP_COLS and the narrower grid is centred inside it
# by paying the difference out as extra left padding (GRID_OFFSET).
POPUP_COLS=34
CHAR_PT=8.6154 # FiraCode advance: 1200/1950 em at 14pt
GRID_WIDTH="$(awk -v n="$GRID_COLS" -v w="$CHAR_PT" 'BEGIN { printf "%d", n * w + 0.999 }')"
POPUP_WIDTH="$(awk -v n="$POPUP_COLS" -v w="$CHAR_PT" 'BEGIN { printf "%d", n * w + 0.999 }')"
GRID_OFFSET=$(((POPUP_COLS - GRID_COLS) / 2)) # in characters, not points
GRID_PAD=14                                   # outer gap, left and right alike

# The event half: how far ahead to look, how many rows to spend on it, and the
# width of the time column ("17:00" plus a space).
EVENT_DAYS=7
MAX_EVENTS=8
EVENT_EXCLUDE="Erinnerungen,Reminders,ToDo,Tasks"
TIME_COLS=6
# One column short of the space that is actually there: a title filling the box
# exactly measures a hair over it and loses its last character to the clip.
TITLE_COLS=$((POPUP_COLS - TIME_COLS - 1))
TIME_WIDTH="$(awk -v n="$TIME_COLS" -v w="$CHAR_PT" 'BEGIN { printf "%d", n * w + 0.999 }')"
CACHE="$STATE/events.cache" # icalBuddy is ~0.3s; the popup should not wait for it

#  3. A single character cannot be given its own colour: an item has exactly
#     two independently coloured text zones (icon and label) drawn side by
#     side, and today sits mid-row. Insetting a background chip with
#     background.padding_left/right does not work either -- sketchybar accepts
#     the values but paints the whole row. Hence brackets, not colour.

mkdir -p "$STATE"

# ---- the grid ------------------------------------------------------------

# Emits the weeks of the current month, one row per line, Monday first.
month_rows() {
	local y m first_dow last_day pad cell i d row
	y="$(date +%Y)"
	m="$(date +%m)"
	# %u is 1..7 with Monday = 1, exactly the column order we want. BSD date
	# wants -v adjustments before -f, hence "first of next month, minus a day".
	first_dow="$(date -j -f '%Y-%m-%d' "$y-$m-01" '+%u')"
	last_day="$(date -j -v+1m -v-1d -f '%Y-%m-%d' "$y-$m-01" '+%-d')"

	pad=$((first_dow - 1)) # blank cells before the 1st
	d=1
	while [ "$d" -le "$last_day" ]; do
		row=""
		for ((i = 0; i < 7; i++)); do
			if [ "$pad" -gt 0 ]; then
				cell="  "
				pad=$((pad - 1))
			elif [ "$d" -le "$last_day" ]; then
				cell="$(printf '%2d' "$d")"
				d=$((d + 1))
			else
				cell="  "
			fi
			row+=" $cell" # one separator before every cell
		done
		printf '%s \n' "$row" # every row is exactly 22 characters
	done
}

# Which week row (1-based) and column (0 = Monday) today falls in.
today_cell() {
	local y m first_dow idx
	y="$(date +%Y)"
	m="$(date +%m)"
	first_dow="$(date -j -f '%Y-%m-%d' "$y-$m-01" '+%u')"
	idx=$((first_dow - 1 + $(date +%-d) - 1))
	printf '%s %s\n' "$((idx / 7 + 1))" "$((idx % 7))"
}

# ---- rendering -----------------------------------------------------------

args=()
row_names=()

# add_row <suffix> <text> <colour> [extra --set args...]
# Strips the leading blank run and pays it back as padding, so the row lands
# where its characters say it should. label.width shrinks by the same amount,
# keeping every row exactly the same total width.
add_row() {
	local name="$ITEM.$1" text="$2" color="$3"
	shift 3
	local lead_ws trimmed lead pad
	lead_ws="${text%%[! ]*}"                 # the leading run of spaces
	trimmed="${text#"$lead_ws"}"             # text without it
	trimmed="${trimmed%"${trimmed##*[! ]}"}" # and without trailing spaces
	lead=${#lead_ws}
	# the grid's own leading blanks plus the offset that centres it in the popup
	pad="$(awk -v n="$((lead + GRID_OFFSET))" -v w="$CHAR_PT" 'BEGIN { printf "%d", n * w + 0.5 }')"

	args+=(--add item "$name" popup."$ITEM"
		--set "$name" icon="" click_script="" "${POPUP_ROW[@]}"
		label="$trimmed" label.color="$color"
		padding_left="$GRID_PAD" padding_right="$GRID_PAD"
		icon.padding_left=0 icon.padding_right=0
		label.padding_left="$pad" label.padding_right=0
		label.width="$POPUP_WIDTH" "$@")
	row_names+=("$name")
}

# A single character cannot be recoloured inside one string, and an item has
# only two independently coloured text zones. So today's row is drawn as both:
# the icon holds today's digits alone (accent) pushed out to that cell, and the
# label holds the rest of the row with today's cell blanked, pulled back
# underneath the icon with a negative padding so it starts at the row origin.
#
#   icon.padding_left = c              (character column of today's digits)
#   label.padding_left = lead - c - len(today)     -- negative, in advances
add_today_row() {
	local name="$ITEM.$2x" suffix="$1" row="$2" col="$3"
	name="$ITEM.$suffix"
	local today len c blanked lead_ws lead icon_pad label_pad

	today="$(date +%-d)"
	len=${#today}
	# digits sit right-aligned in the 2-character cell at column $col
	c=$((3 * col + 1 + (2 - len)))

	# same row with today's two cell characters replaced by blanks
	blanked="${row:0:$((3 * col + 1))}  ${row:$((3 * col + 3))}"
	lead_ws="${blanked%%[! ]*}"
	lead=${#lead_ws}
	blanked="${blanked#"$lead_ws"}"
	blanked="${blanked%"${blanked##*[! ]}"}"

	icon_pad="$(awk -v c="$((GRID_OFFSET + c))" -v w="$CHAR_PT" 'BEGIN { printf "%d", c * w + 0.5 }')"
	# An item is as wide as: padding + icon.padding_left + icon ink + label.width
	# + padding. The icon zone here is large, so the label box has to give back
	# exactly that much or this row would be wider than the others -- and with
	# popup.align=right a wider row pushes every other row inwards.
	local icon_ink label_w
	icon_ink="$(awk -v n="$len" -v w="$CHAR_PT" 'BEGIN { printf "%d", n * w + 0.5 }')"
	label_w=$((POPUP_WIDTH - icon_pad - icon_ink))
	# No GRID_OFFSET here: the label is positioned relative to the end of the icon
	# zone, and that zone already carries the offset, so both shift together.
	label_pad="$(awk -v l="$lead" -v c="$c" -v n="$len" -v w="$CHAR_PT" \
		'BEGIN { printf "%d", (l - c - n) * w - 0.5 }')"

	args+=(--add item "$name" popup."$ITEM"
		--set "$name" "${POPUP_ROW[@]}"
		padding_left="$GRID_PAD" padding_right="$GRID_PAD"
		icon="$today" icon.color="$C_TODAY"
		icon.padding_left="$icon_pad" icon.padding_right=0
		label="$blanked" label.color="$C_TEXT"
		label.padding_left="$label_pad" label.padding_right=0
		label.width="$label_w")
	row_names+=("$name")
}

# ---- the events ----------------------------------------------------------

# A plain full-width row: no grid centring, nothing clickable.
add_text_row() { # add_text_row <suffix> <text> <colour>
	local name="$ITEM.$1"
	args+=(--add item "$name" popup."$ITEM"
		--set "$name" icon="" click_script="" "${POPUP_ROW[@]}"
		label="$2" label.color="$3"
		padding_left="$GRID_PAD" padding_right="$GRID_PAD"
		icon.padding_left=0 icon.padding_right=0
		label.padding_left=0 label.padding_right=0
		label.width="$POPUP_WIDTH")
	row_names+=("$name")
}

# One event. The two text zones fall out naturally here: the icon holds the
# start time in its own colour, the label holds the title. icon.width pins the
# time column instead of letting it be measured, so the titles line up.
#
# icalBuddy 1.10.1 emits nothing for the uid property, so there is no way to
# deep-link a row to its event -- clicking just opens Calendar.
add_event_row() { # add_event_row <suffix> <time> <title>
	local name="$ITEM.$1"
	args+=(--add item "$name" popup."$ITEM"
		--set "$name" "${POPUP_ROW[@]}"
		padding_left="$GRID_PAD" padding_right="$GRID_PAD"
		icon="$2" icon.color="$C_TIME"
		icon.width="$TIME_WIDTH" icon.padding_left=0 icon.padding_right=0
		label="$3" label.color="$C_TEXT"
		label.width="$((POPUP_WIDTH - TIME_WIDTH))"
		label.padding_left=0 label.padding_right=0
		click_script="open -a Calendar; sketchybar --set $ITEM popup.drawing=off")
	row_names+=("$name")
}

# Upcoming events as "<date>[ at <time>]@<title>", newest reading cached for a
# minute so that opening the popup twice in a row does not pay for icalBuddy
# twice. stderr is folded in deliberately: a denied lookup arrives as a plain
# "error: No calendars." line and must not read as an empty week.
events_lines() {
	if [ -n "$(find "$CACHE" -mmin -1 2>/dev/null)" ]; then
		cat "$CACHE"
		return 0
	fi
	icalBuddy -n -nc -nrd -eed -b "" \
		-po "datetime,title" -iep "datetime,title" -ps "|@|" \
		-df "%Y-%m-%d" -tf "%H:%M" -ec "$EVENT_EXCLUDE" -li 20 \
		"eventsToday+$EVENT_DAYS" >"$CACHE.tmp" 2>&1
	mv -f "$CACHE.tmp" "$CACHE" 2>/dev/null
	cat "$CACHE" 2>/dev/null
}

add_event_rows() {
	local out line when title time day prev_day="" head today
	local n=0 total=0

	command -v icalBuddy >/dev/null 2>&1 || {
		add_text_row events.err "icalBuddy missing" "$C_ERR"
		return 0
	}

	out="$(events_lines)"
	case "$out" in
	*"No calendars."* | *"error:"*)
		add_text_row events.err "no calendar access" "$C_ERR"
		return 0
		;;
	esac

	today="$(date +%Y-%m-%d)"
	while IFS= read -r line; do
		[ -n "$line" ] || continue
		when="${line%%@*}"
		title="${line#*@}"
		[ -n "$title" ] || continue
		day="${when%% *}" # the date is the first field either way
		case "$when" in
		*" at "*) time="${when##* at }" ;;
		*) time="·" ;; # all-day: birthdays, holidays
		esac

		total=$((total + 1))
		[ "$n" -ge "$MAX_EVENTS" ] && continue

		if [ "$day" != "$prev_day" ]; then
			if [ "$day" = "$today" ]; then
				head="Today"
			else
				head="$(date -j -f '%Y-%m-%d' "$day" '+%a %d.%m.' 2>/dev/null)"
			fi
			add_text_row "events.day.$total" "${head:-$day}" "$C_DIM"
			prev_day="$day"
		fi

		n=$((n + 1))
		[ "${#title}" -gt "$TITLE_COLS" ] && title="${title:0:$((TITLE_COLS - 1))}…"
		add_event_row "events.$n" "$time" "$title"
	done <<EOF
$out
EOF

	if [ "$total" -eq 0 ]; then
		add_text_row events.none "nothing in the next $EVENT_DAYS days" "$C_DIM"
	elif [ "$total" -gt "$n" ]; then
		add_text_row events.more "… $((total - n)) more" "$C_DIM"
	fi
}

build() {
	local title dow n=0 row

	# tear down the rows of the previous build
	if [ -s "$ITEMS" ]; then
		while read -r it; do [ -n "$it" ] && args+=(--remove "$it"); done <"$ITEMS"
	fi
	: >"$ITEMS"

	title="$(date '+%B %Y')"
	dow=" Mo Tu We Th Fr Sa Su "

	# month name, centred over the grid
	add_row head "$(printf '%*s' $(((GRID_COLS + ${#title}) / 2)) "$title")" "$C_ACCENT"
	add_row dow "$dow" "$C_DIM"

	local tweek tcol
	IFS=' ' read -r tweek tcol < <(today_cell)

	while IFS= read -r row; do
		n=$((n + 1))
		if [ "$n" = "$tweek" ]; then
			add_today_row "week.$n" "$row" "$tcol"
		else
			add_row "week.$n" "$row" "$C_TEXT"
		fi
	done < <(month_rows)

	add_text_row sep "$(printf '─%.0s' $(seq "$POPUP_COLS"))" "$C_DIM"
	add_event_rows

	sketchybar "${args[@]}" >/dev/null 2>&1
	printf '%s\n' "${row_names[@]}" >"$ITEMS"
}

build
