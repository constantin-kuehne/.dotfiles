#!/bin/bash
# gpu_grid.sh — SketchyBar plugin: GPU allocation across the cluster's GPU nodes.
#
# Reuses the same poll script as the GpuGrid desktop widget
# (~/.local/bin/gpugrid.sh) and its config in ~/.config/gpugrid/config
# (GPUGRID_HOST / GPUGRID_TYPES).
#
# The bar label shows how many GPUs are free; clicking opens a popup grouped by
# GPU type, one row per node: ▮ = in use, ▯ = free, plus who is running there.
# Right-click forces a refresh.
#
# As with slurm_jobs.sh, the SSH poll happens in the background — the bar always
# renders from a cache first.
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

POLL="${GPUGRID_POLL:-$HOME/.local/bin/gpugrid.sh}"
STATE="$HOME/.cache/hpi-slurm-sketchybar"          # popup bookkeeping
CACHE="${HPI_CACHE_DIR:-$HOME/.cache/hpi-slurm}/gpus.out"   # shared with the app + CLI
ITEMS="$STATE/gpus.items"
NAME="${NAME:-gpus}"
# GPUGRID_BAR_STYLE=total → "12 free";  =types → "b200 4 · h100 0"
BAR_STYLE="${GPUGRID_BAR_STYLE:-total}"
# Popup sizing. The width is pinned on the header row so the popup does not
# resize as jobs come and go, and ROW_PAD is trailing slack on every row:
# SketchyBar measures a label instead of assuming a monospace advance, and runs
# of spaces measure short, so a column-aligned row would lose its last character.
USER_CHARS="${GPUGRID_POPUP_USER_CHARS:-52}"   # how much of a node's user list to show
ROW_PAD="${GPUGRID_POPUP_ROW_PAD:-32}"
POPUP_WIDTH="${GPUGRID_POPUP_WIDTH:-820}"      # fits the widest row this layout makes

ICON="󰾲"                       # nf-md-expansion_card_variant — a graphics card

# Colours come from the bar's shared palette when it has one; the fallbacks are
# the same kanagawa values, so the plugin also works in a bare config.
PALETTE="${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
[ -f "$PALETTE" ] && . "$PALETTE"
C_TEXT="${WHITE:-0xffdcd7ba}"
C_FREE="${GREEN:-0xff98bb6c}"   # GPUs available
C_BUSY="${YELLOW:-0xffe6c384}"  # everything allocated
C_DIM="${GRAY:-0xff727169}"
C_ERR="${RED:-0xffff5d62}"

[ -f "$HOME/.config/gpugrid/config" ] && . "$HOME/.config/gpugrid/config"
TYPES="${GPUGRID_TYPES:-b200 a100_80gb rtx_pro_6000 h100}"   # popup group order

mkdir -p "$STATE"

# ---- polling -------------------------------------------------------------

refresh() {
  if [ ! -x "$POLL" ]; then printf '@@STATUS nopoll\n' >"$CACHE"; return 0; fi
  # gpugrid.sh / jobb-widget.sh are cache-first and hold their own lock, so this
  # is just a nudge: it goes out over SSH only when the shared reading is stale.
  "$POLL" poll >/dev/null 2>&1
  return 0
}

# NODE lines → "type \t name \t capacity \t used \t free \t down \t users".
# A node in DOWN/DRAIN/MAINT/… has no usable GPUs, so its free count is 0 —
# the same rule the desktop widget applies.
nodes_tsv() {
  [ -s "$CACHE" ] || return 0
  awk -F'|' '
    $1 == "JOB"  { if (index("," users[$2] ",", "," $3 ",") == 0)
                     users[$2] = (users[$2] == "" ? $3 : users[$2] "," $3)
                   next }
    $1 == "NODE" { n++; name[n] = $2; type[n] = $3; cap[n] = $4; use[n] = $5; st[n] = toupper($6) }
    END {
      for (i = 1; i <= n; i++) {
        down = (st[i] ~ /DOWN|DRAIN|MAINT|NOT_RESPONDING|FAIL|POWER/) ? 1 : 0
        free = down ? 0 : cap[i] - use[i]
        if (free < 0) free = 0
        printf "%s\t%s\t%d\t%d\t%d\t%d\t%s\n", type[i], name[i], cap[i], use[i], free, down, users[name[i]]
      }
    }
  ' "$CACHE"
}

# Fit a comma-separated user list into `budget` characters, cutting only on the
# commas so names stay whole, and reporting the rest as "+N". A plain character
# clip lands mid-name almost every time — hpi usernames are first.last.
clip_users() {
  awk -v s="$1" -v budget="$2" 'BEGIN {
    n = split(s, a, ",")
    out = ""; shown = 0
    for (i = 1; i <= n; i++) {
      cand = (out == "" ? a[i] : out "," a[i])
      # keep room for the " +N" marker while names remain
      if (shown > 0 && length(cand) + (i < n ? 4 : 0) > budget) break
      out = cand; shown++
    }
    if (shown < n) out = out " +" (n - shown)
    # a single name longer than the whole budget has no comma to cut on
    if (length(out) > budget) out = substr(out, 1, budget - 1) "…"
    print out
  }'
}

# "▮▮▯▯    " — one square per GPU, padded to a fixed 8-column field. Nodes with
# more than 8 GPUs get blanks and are read from the numbers instead. The padding
# is done here rather than with printf's %-8.8s because those squares are
# multi-byte and printf would count (and truncate) bytes.
bars() {
  local used="$1" cap="$2" i out="" drawn=0
  if [ "$cap" -le 8 ]; then
    for ((i = 0; i < cap; i++)); do
      if [ "$i" -lt "$used" ]; then out="${out}▮"; else out="${out}▯"; fi
    done
    drawn="$cap"
  fi
  for ((i = drawn; i < 8; i++)); do out="${out} "; done
  printf '%s' "$out"
}

# ---- rendering -----------------------------------------------------------

# True while this item's popup is on screen.
popup_open() {
  [ "$(sketchybar --query "$NAME" 2>/dev/null |
       awk '/"popup"/ { p = 1 } p && /"drawing"/ {
              gsub(/[",]/, ""); print $2; exit }')" = "on" ]
}

# $1: 1 to (re)build the popup rows, 0 for the bar item alone. The per-type
# totals below always run -- the bar label is derived from them -- but a closed
# popup does not need its 19 rows torn down and re-added every 180s, which is a
# bar-wide re-layout nobody is watching. Rows are built on the way open instead.
render() {
  local status="unknown" args=() row_names=() n=0 free_total=0
  local rows="${1:-0}"
  local table summary ordered type t nname cap used free down users line

  [ -s "$CACHE" ] && status="$(awk '$1 == "@@STATUS" {print $2; exit}' "$CACHE")"
  [ -n "$status" ] || status="unknown"

  if [ "$rows" = 1 ]; then
    # tear down the popup rows of the previous render
    if [ -s "$ITEMS" ]; then
      while read -r t; do [ -n "$t" ] && args+=(--remove "$t"); done <"$ITEMS"
    fi
    : >"$ITEMS"
  fi

  table="$(nodes_tsv)"
  # per-type totals: "type \t free \t capacity"
  summary=""
  [ -n "$table" ] && summary="$(printf '%s\n' "$table" | awk -F'\t' '
      { f[$1] += $5; c[$1] += $3 }
      END { for (t in f) printf "%s\t%d\t%d\n", t, f[t], c[t] }' | sort)"

  # configured types first, then anything else the cluster reported
  ordered=""
  for type in $TYPES; do
    printf '%s\n' "$summary" | cut -f1 | grep -qxF "$type" && ordered="$ordered $type"
  done
  for type in $(printf '%s\n' "$summary" | cut -f1); do
    case " $ordered " in *" $type "*) ;; *) ordered="$ordered $type" ;; esac
  done

  if [ "$rows" = 1 ]; then
    args+=(--add item "$NAME.head" popup."$NAME"
           --set "$NAME.head" icon="" label.color=$C_DIM click_script=""
                width="$POPUP_WIDTH" label.padding_right="$ROW_PAD"
                label="${GPUGRID_HOST:-gpu nodes} · $(date +%H:%M)")
    row_names+=("$NAME.head")
  fi

  for type in $ordered; do
    local t_free t_cap
    t_free="$(printf '%s\n' "$summary" | awk -F'\t' -v t="$type" '$1 == t {print $2; exit}')"
    free_total=$((free_total + t_free))
    # $free_total is what the bar label needs; the capacity, the per-node rows
    # and their squares are only ever seen inside the popup.
    [ "$rows" = 1 ] || continue
    t_cap="$(printf '%s\n' "$summary"  | awk -F'\t' -v t="$type" '$1 == t {print $3; exit}')"

    n=$((n + 1))
    args+=(--add item "$NAME.row.$n" popup."$NAME"
           --set "$NAME.row.$n" icon="" click_script="" label.padding_right="$ROW_PAD"
                label="$(printf '%-14.14s %s/%s free' "$type" "$t_free" "$t_cap")"
                label.color=$([ "$t_free" -gt 0 ] && echo $C_FREE || echo $C_BUSY))
    row_names+=("$NAME.row.$n")

    while IFS=$'\t' read -r t nname cap used free down users; do
      # keep one busy node from stretching the popup across the screen;
      # POPUP_WIDTH is what sets the width, not the longest row
      [ "${#users}" -gt "$USER_CHARS" ] && users="$(clip_users "$users" "$USER_CHARS")"
      if [ "$down" = "1" ]; then
        # "× down  " is 8 columns wide, like the squares field it replaces.
        # ×/▮/▯ all live in the text font — a glyph the bar font lacks would be
        # drawn from a fallback at a different width and skew the columns.
        line="$(printf '  %-16.16s %s %2d/%-2d %s' "$nname" "× down  " 0 "$cap" "$users")"
      else
        line="$(printf '  %-16.16s %s %2d/%-2d %s' \
                "$nname" "$(bars "$used" "$cap")" "$free" "$cap" "$users")"
      fi
      n=$((n + 1))
      args+=(--add item "$NAME.row.$n" popup."$NAME"
             --set "$NAME.row.$n" icon="" label="$line" click_script="" label.padding_right="$ROW_PAD"
                  label.color=$([ "$down" = "1" ] && echo $C_DIM || echo $C_TEXT))
      row_names+=("$NAME.row.$n")
    done < <(printf '%s\n' "$table" | awk -F'\t' -v t="$type" '$1 == t' | sort -t"$(printf '\t')" -k2,2)
  done

  local label icon_color=$C_TEXT
  case "$status" in
    ok)
      if [ "$BAR_STYLE" = "types" ] && [ -n "$ordered" ]; then
        label=""
        for type in $ordered; do
          t_free="$(printf '%s\n' "$summary" | awk -F'\t' -v t="$type" '$1 == t {print $2; exit}')"
          label="${label:+$label · }${type%%_*} $t_free"
        done
      else
        label="$free_total free"
      fi
      if [ "$free_total" -gt 0 ]; then icon_color=$C_FREE; else icon_color=$C_BUSY; fi ;;
    stopped)      label="paused"; icon_color=$C_DIM ;;
    disconnected) label="no ssh"; icon_color=$C_ERR ;;
    nopoll)       label="setup";  icon_color=$C_ERR ;;
    *)            label="…";      icon_color=$C_DIM ;;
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
    render                                    # instant, from the cache
    { refresh && render; } >/dev/null 2>&1 &  # then the fresh SSH poll
    ;;
esac
