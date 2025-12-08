#!/usr/bin/env bash

# make sure it's executable with:
# chmod +x ~/.config/sketchybar/plugins/aerospace.sh

mode=$(aerospace list-modes --current)
sketchybar --set $NAME label="$mode"

