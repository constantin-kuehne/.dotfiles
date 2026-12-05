#!/usr/bin/env bash
# meeting.sh — the next timed calendar event today.
#
# Violet normally, red once it starts within $WARN_MIN minutes, muted grey when
# the day has no meetings left. The icon lives in sketchybarrc, so this only
# ever sets the label and the colours.
#
# Reads Apple Calendar through icalBuddy (brew install ical-buddy), which means
# the bar needs Calendar access -- and by default it does not have it. TCC
# attributes the request to the *responsible* app, which here is AeroSpace
# (it launches sketchybar via after-startup-command), and AeroSpace ships no
# NSCalendarsUsageDescription, so macOS denies without ever prompting and the
# app never appears under Privacy & Security > Calendars. Terminals that do
# work -- kitty, iTerm2 -- declare that key precisely so their child processes
# can ask. Until that is sorted the item says "no calendar access" rather than
# claiming the day is free; see the notes next to icalbuddy_lines().
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
# Titles are trimmed by character below, and sketchybar hands plugins a bare
# environment, so pin a UTF-8 locale or an umlaut gets cut in half.
export LANG="${LANG:-en_US.UTF-8}"

NAME="${NAME:-meeting}"

PALETTE="${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
[ -f "$PALETTE" ] && . "$PALETTE"
C_NEXT="${VIOLET:-0xff957fb8}" # a meeting is coming up
C_SOON="${RED:-0xffff5d62}"    # ... and it starts within WARN_MIN
C_IDLE="${GRAY:-0xff727169}"   # nothing left today
C_ERR="${ORANGE:-0xffffa066}"  # icalBuddy missing or access denied

# Calendars that hold no meetings: holidays, birthdays, reminder lists.
EXCLUDE="Deutsche Feiertage,Germany holidays,United States holidays,Birthdays,Geburtstage,Erinnerungen,Reminders,ToDo,Tasks"

MAX=24      # longest title drawn, in characters
WARN_MIN=10 # minutes before the start at which the item turns red

set_item() { # set_item <label> <colour>
	sketchybar --set "$NAME" drawing=on label="$1" \
		icon.color="$2" label.color="$2" >/dev/null 2>&1
}

# Today's timed events, one per line, as "<start> - <end>@<title>".
#
#   -n    only what is still to come      -ea   drop all-day events
#   -nrd  absolute times, never "today"   -df ""  date omitted, time is enough
#
# stderr is folded into stdout on purpose: a denied TCC lookup is reported as a
# plain "error: No calendars." line, and telling that apart from a genuinely
# empty day is the difference between a real state and a silent lie.
icalbuddy_lines() {
	icalBuddy -n -ea -nc -nrd -b "" \
		-po "datetime,title" -iep "datetime,title" -ps "|@|" \
		-df "" -tf "%H:%M" -ec "$EXCLUDE" -li 5 eventsToday 2>&1
}

command -v icalBuddy >/dev/null 2>&1 || {
	set_item "icalBuddy missing" "$C_ERR"
	exit 0
}

OUT="$(icalbuddy_lines)"

case "$OUT" in
*"No calendars."* | *"error:"*)
	set_item "no calendar access" "$C_ERR"
	exit 0
	;;
esac

# The first line whose leading property really is a HH:MM time. Anything else
# is a stray note or a wrapped property, and skipping it keeps a malformed line
# from being drawn as if it were a meeting.
LINE=""
while IFS= read -r l; do
	case "${l%%@*}" in
	[0-9][0-9]:[0-9][0-9]*)
		LINE="$l"
		break
		;;
	esac
done <<EOF
$OUT
EOF

if [ -z "$LINE" ]; then
	set_item "No more meetings today" "$C_IDLE"
	exit 0
fi

TITLE="${LINE#*@}"     # everything after the first @
TIMEPART="${LINE%%@*}" # "13:30 - 15:00"
TIME="${TIMEPART%% *}" # start time, "13:30"

# Minutes until it starts. 10# keeps 08 and 09 from being read as octal.
NOW_MIN=$((10#$(date +%H) * 60 + 10#$(date +%M)))
EV_MIN=$((10#${TIME%%:*} * 60 + 10#${TIME#*:}))
DIFF=$((EV_MIN - NOW_MIN))

COLOR="$C_NEXT"
# A meeting already under way has DIFF < 0 and stays violet; only the approach
# is worth shouting about.
if [ "$DIFF" -ge 0 ] && [ "$DIFF" -le "$WARN_MIN" ]; then
	COLOR="$C_SOON"
fi

# Trim by character, not by byte: printf '%.24s' would cut a German title
# mid-umlaut and draw a replacement box.
if [ "${#TITLE}" -gt "$MAX" ]; then
	TITLE="${TITLE:0:$((MAX - 1))}…"
fi

set_item "$TIME $TITLE" "$COLOR"
