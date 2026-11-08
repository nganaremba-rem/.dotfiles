# shellcheck shell=bash
# wm backend: niri. Sourced by `wm`.

backend_dpms_off() {
  niri msg action power-off-monitors >/dev/null
}

backend_dpms_on() {
  niri msg action power-on-monitors >/dev/null
}

backend_focused_output() {
  niri msg -j focused-output | jq -r '.name // empty'
}

# niri turns the laptop panel off and on with the lid by itself.
backend_lid_close() { :; }
backend_lid_open() { :; }
