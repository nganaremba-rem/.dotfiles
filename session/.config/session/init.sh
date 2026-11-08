#!/bin/bash

# Idle policy for Hyprland, niri and mango, started once by each compositor's autostart.
#   5 min  lock the screen
#   5 min 10 s  screens off (and back on at the first input)
#   before sleep  lock
# Which compositor is running, and how it switches screens off, is omarchy-wm's job.

if pgrep -x swayidle >/dev/null; then
  exit 0
fi

# Shell panel in use (panel-switch sets this flag): its own idle timer locks and
# blanks the screen, so swayidle only locks before sleep. Running both idle
# lockers at once makes them race for the session lock. sleep-lock waits until
# the lock screen is really up, so the desktop never shows on wake.
# Hyprland does not run the shell, so it always uses hyprlock.
if [[ -f $HOME/.local/state/omarchy/toggles/shell-panel && $(oq omarchy-wm name 2>/dev/null) != "hypr" ]]; then
  exec swayidle -w before-sleep 'oq omarchy-system-sleep-lock'
fi

lock_cmd='pgrep -x hyprlock >/dev/null || hyprlock'

swayidle \
  timeout 300 "$lock_cmd" \
  timeout 310 'oq omarchy-wm dpms off' resume 'oq omarchy-wm dpms on' \
  before-sleep "$lock_cmd"
