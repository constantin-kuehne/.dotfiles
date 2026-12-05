#!/usr/bin/env bash

# Some events send additional information specific to the event in the $INFO
# variable. E.g. the front_app_switched event sends the name of the newly
# focused application in the $INFO variable:
# https://felixkratz.github.io/SketchyBar/config/events#events-and-scripting

source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"

if [ "$SENDER" = "front_app_switched" ]; then
  # This item draws no icon, so the label itself carries the accent colour.
  sketchybar --set "$NAME" label="$INFO" label.color=$BLUE
fi
