# shellcheck shell=bash
# wm backend: mango. Sourced by `wm`.
#
# Never blank a screen with `wlr-randr --output X --off`: that removes the
# output from Wayland, and the lock screen then has nothing to draw on after
# resume (black screen). sleep_monitor / wakeup_monitor are real DPMS.

readonly LAPTOP_PANEL_PATTERN='^(eDP|LVDS|DSI)-'

backend_dpms_off() {
  mmsg dispatch sleep_monitor >/dev/null
}

backend_dpms_on() {
  local output
  mmsg dispatch wakeup_monitor >/dev/null
  # Self-heal: bring back any output that is truly disabled, not just asleep.
  for output in $(wlr-randr --json | jq -r '.[] | select(.enabled == false) | .name'); do
    wlr-randr --output "$output" --on
  done
}

backend_focused_output() {
  local output
  output=$(mmsg get focusing-client 2>/dev/null | jq -r '.monitor // empty')
  # No focused window: fall back to the active monitor.
  if [[ -z $output ]]; then
    output=$(mmsg get all-monitors | jq -r '([.monitors[] | select(.active)][0] // .monitors[0]).name')
  fi
  echo "$output"
}

# --- lid ----------------------------------------------------------------

laptop_panel() {
  wlr-randr --json | jq -r --arg pattern "$LAPTOP_PANEL_PATTERN" \
    '.[] | select(.name | test($pattern)) | .name' | head -n1
}

output_enabled() {
  wlr-randr --json | jq -e --arg name "$1" '.[] | select(.name == $name) | .enabled' >/dev/null
}

# True when a screen other than the laptop panel is switched on.
external_screen_on() {
  wlr-randr --json | jq -e --arg pattern "$LAPTOP_PANEL_PATTERN" \
    '[.[] | select((.name | test($pattern) | not) and .enabled)] | length > 0' >/dev/null
}

# Lid closed with another screen attached: switch the laptop panel off. With no
# other screen, leave it alone and let logind suspend; otherwise the session
# would be left with no output at all.
backend_lid_close() {
  local panel
  panel=$(laptop_panel)
  if [[ -n $panel ]] && output_enabled "$panel" && external_screen_on; then
    mmsg dispatch "disable_monitor,$panel" >/dev/null
  fi
}

backend_lid_open() {
  local panel
  panel=$(laptop_panel)
  if [[ -n $panel ]] && ! output_enabled "$panel"; then
    mmsg dispatch "enable_monitor,$panel" >/dev/null
  fi
  backend_dpms_on
}
