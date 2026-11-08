# shellcheck shell=bash
# wm backend: Hyprland. Sourced by `wm`.

# Hyprland 0.55+ takes Lua dispatch strings; older builds take the classic
# `dpms` dispatcher. Try the Lua form first, then the classic one.
hypr_dpms() {
  local action=$1 classic=$2
  hyprctl dispatch "hl.dsp.dpms({ action = \"$action\" })" >/dev/null 2>&1 \
    || hyprctl dispatch dpms "$classic" >/dev/null 2>&1
}

backend_dpms_off() {
  hypr_dpms disable off
}

backend_dpms_on() {
  # Skip when every active display is already lit: a redundant DPMS enable right
  # after resume forces another modeset, which blanks the panel for a beat.
  if hyprctl monitors -j 2>/dev/null \
    | jq -e '[.[] | select(.disabled == false)] | length > 0 and all(.dpmsStatus)' >/dev/null 2>&1; then
    return 0
  fi
  hypr_dpms enable on
}

backend_focused_output() {
  hyprctl monitors -j | jq -r '.[] | select(.focused) | .name'
}

# Hyprland binds the lid switch itself.
backend_lid_close() { :; }
backend_lid_open() { :; }
