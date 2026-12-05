#!/bin/bash
# slurm_jobs.sh — SketchyBar plugin: your live SLURM queue (squeue --me).
#
# Reuses the same poll script as the Jobb desktop widget
# (~/.local/bin/jobb-widget.sh), so it shares the config in ~/.config/jobb/config
# and the multiplexed SSH connection settings.
#
# The bar label shows running / pending counts; clicking opens a popup with one
# row per job (click a row to copy its job id). Right-click forces a refresh.
#
# SketchyBar runs this on a timer and on the events the item subscribes to. The
# SSH poll never blocks the bar: we render from a cache first, then refresh in
# the background and render again.
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

POLL="${JOBB_POLL:-$HOME/.local/bin/jobb-widget.sh}"
STATE="$HOME/.cache/hpi-slurm-sketchybar"          # popup bookkeeping
CACHE="${HPI_CACHE_DIR:-$HOME/.cache/hpi-slurm}/jobs.out"   # shared with the app + CLI
ITEMS="$STATE/jobs.items"      # popup rows created by the last render, to remove
NAME="${NAME:-slurm}"
MAX_ROWS="${JOBB_BAR_MAX_ROWS:-12}"
NAME_COLS="${JOBB_BAR_NAME_COLS:-26}"   # width of the job-name column
# SketchyBar measures a label rather than assuming a monospace advance, and runs
# of spaces measure short, so a column-aligned row loses its tail without this.
ROW_PAD="${JOBB_BAR_ROW_PAD:-32}"

ICON="󱖫"                       # nf-md-list_status — a queue with per-entry state

# Colours come from the bar's shared palette when it has one; the fallbacks are
# the same kanagawa values, so the plugin also works in a bare config.
PALETTE="${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
[ -f "$PALETTE" ] && . "$PALETTE"
C_TEXT="${WHITE:-0xffdcd7ba}"
C_RUN="${GREEN:-0xff98bb6c}"    # running
C_PEND="${YELLOW:-0xffe6c384}"  # pending
C_DIM="${GRAY:-0xff727169}"     # idle / paused
C_ERR="${RED:-0xffff5d62}"      # disconnected / not installed

mkdir -p "$STATE"

# ---- polling -------------------------------------------------------------

refresh() {
  if [ ! -x "$POLL" ]; then printf '@@STATUS nopoll\n' >"$CACHE"; return 0; fi
  # gpugrid.sh / jobb-widget.sh are cache-first and hold their own lock, so this
  # is just a nudge: it goes out over SSH only when the shared reading is stale.
  "$POLL" poll >/dev/null 2>&1
  return 0
}

# squeue rows → "id \t name \t state \t time \t partition \t nodelist/reason".
# Same columns as the widget: %.18i %.50j %.8u %.2t %.10M %.6D %.16P %R
jobs_tsv() {
  [ -s "$CACHE" ] || return 0
  awk '
    /^@@/     { next }
    !header++ { next }                       # squeue’s own header row
    NF >= 7 {
      reason = ""
      for (i = 8; i <= NF; i++) reason = reason (i > 8 ? " " : "") $i
      printf "%s\t%s\t%s\t%s\t%s\t%s\n", $1, $2, $4, $5, $7, reason
    }
  ' "$CACHE"
}

# ---- rendering -----------------------------------------------------------

# True while this item's popup is on screen.
popup_open() {
  [ "$(sketchybar --query "$NAME" 2>/dev/null |
       awk '/"popup"/ { p = 1 } p && /"drawing"/ {
              gsub(/[",]/, ""); print $2; exit }')" = "on" ]
}

# $1: 1 to (re)build the popup rows, 0 for the bar item alone. The counting
# below always runs -- the bar label is derived from it -- but a closed popup
# does not need its rows torn down and re-added on every 60s tick, which is a
# bar-wide re-layout for something nobody is looking at. Rows are built on the
# way open instead; rendering from the cache makes that cheap.
render() {
  local status="unknown" host="" args=() row_names=() n=0 run=0 pend=0 total=0
  local rows="${1:-0}"
  if [ -s "$CACHE" ]; then
    status="$(awk '$1=="@@STATUS"{print $2; exit}' "$CACHE")"
    host="$(awk '$1=="@@HOST"{print $2; exit}' "$CACHE")"
    [ -n "$status" ] || status="unknown"
  fi

  if [ "$rows" = 1 ]; then
    # tear down the popup rows of the previous render
    if [ -s "$ITEMS" ]; then
      while read -r it; do [ -n "$it" ] && args+=(--remove "$it"); done <"$ITEMS"
    fi
    : >"$ITEMS"

    # popup header: host + time of this poll
    args+=(--add item "$NAME.head" popup."$NAME"
           --set "$NAME.head" icon="" label.color=$C_DIM label.padding_right="$ROW_PAD"
                label="${host:-slurm} · $(date +%H:%M)" click_script="")
    row_names+=("$NAME.head")
  fi

  local id jname st jtime part reason dot color line
  while IFS=$'\t' read -r id jname st jtime part reason; do
    total=$((total + 1))
    # ● ○ ◐ are in the text font, so the rows stay aligned; Nerd Font glyphs are
    # double-width in the non-Mono variants and would not be
    case "$st" in
      R)  run=$((run + 1));   color=$C_RUN;  dot="●" ;;   # running
      PD) pend=$((pend + 1)); color=$C_PEND; dot="○" ;;   # pending
      *)  color=$C_DIM; dot="◐" ;;                        # completing / other
    esac
    [ "$n" -ge "$MAX_ROWS" ] && continue
    n=$((n + 1))
    [ "$rows" = 1 ] || continue   # counted; the row itself is only built on open
    # Mark clipped text with an ellipsis instead of letting printf's %.Ns cut it
    # silently — a shortened job name otherwise reads as the real one. Clipping
    # to exactly NAME_COLS characters is what keeps the columns aligned: printf
    # pads by *bytes*, and "…" is three of them, so a shorter name plus an
    # ellipsis would under-pad the field.
    [ "${#jname}" -gt "$NAME_COLS" ] && jname="${jname:0:$((NAME_COLS - 1))}…"
    # pending jobs carry a long (ReqNodeNotAvail, UnavailableNodes:gx[…]) reason
    [ "${#reason}" -gt 34 ] && reason="${reason:0:33}…"
    line="$(printf '%-9.9s %-*s %8.8s  %-10.10s %s' \
            "$id" "$NAME_COLS" "$jname" "$jtime" "${part:-—}" "$reason")"
    args+=(--add item "$NAME.job.$n" popup."$NAME"
           --set "$NAME.job.$n" icon="$dot" icon.color="$color" label="$line" label.padding_right="$ROW_PAD"
                click_script="printf %s '$id' | pbcopy; sketchybar --set $NAME popup.drawing=off")
    row_names+=("$NAME.job.$n")
  done < <(jobs_tsv)

  if [ "$rows" = 1 ] && [ "$total" -gt "$n" ]; then
    args+=(--add item "$NAME.more" popup."$NAME"
           --set "$NAME.more" icon="" label.color=$C_DIM label.padding_right="$ROW_PAD"
                label="… $((total - n)) more" click_script="")
    row_names+=("$NAME.more")
  fi

  local label icon_color=$C_TEXT
  case "$status" in
    ok)
      if [ "$total" -eq 0 ]; then
        label="idle"; icon_color=$C_DIM
      else
        label="${run}R"
        [ "$pend" -gt 0 ] && label="$label ${pend}P"
        [ "$run" -gt 0 ] && icon_color=$C_RUN || icon_color=$C_PEND
      fi ;;
    stopped)      label="paused";   icon_color=$C_DIM ;;
    disconnected) label="no ssh";   icon_color=$C_ERR ;;
    nopoll)       label="setup";    icon_color=$C_ERR ;;
    *)            label="…";        icon_color=$C_DIM ;;
  esac

  args+=(--set "$NAME" icon="$ICON" icon.color="$icon_color" label="$label")
  sketchybar "${args[@]}" >/dev/null 2>&1
  # Only when rows were built: row_names is empty otherwise, and expanding an
  # empty array under `set -u` is an error in the bash 3.2 this runs on.
  if [ "$rows" = 1 ]; then printf '%s\n' "${row_names[@]}" >"$ITEMS"; fi
  return 0
}

# ---- entry point ---------------------------------------------------------

case "${SENDER:-routine}" in
  mouse.clicked)
    if [ "${BUTTON:-left}" = "right" ]; then
      sketchybar --set "$NAME" label="…" >/dev/null 2>&1
      # Rows only when the popup is closed: rebuilding underneath an open one
      # flickers and drops the selection popup.sh painted on a row.
      if popup_open; then
        { refresh && render 0; } >/dev/null 2>&1 &
      else
        { refresh && render 1; } >/dev/null 2>&1 &
      fi
    elif popup_open; then
      sketchybar --set "$NAME" popup.drawing=off >/dev/null 2>&1
    else
      render 1                                     # build the rows, from cache
      sketchybar --set "$NAME" popup.drawing=on >/dev/null 2>&1
    fi ;;
  mouse.exited.global)
  # left open on purpose from the keyboard; esc closes it
  [ -f "$HOME/.cache/sketchybar-popup/keyboard" ] && exit 0
    sketchybar --set "$NAME" popup.drawing=off >/dev/null 2>&1 ;;
  *)
    render                                  # instant, from the cache
    { refresh && render; } >/dev/null 2>&1 &  # then the fresh SSH poll
    ;;
esac
