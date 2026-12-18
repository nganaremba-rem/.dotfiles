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

backend_focused_pid() {
  niri msg -j focused-window | jq -r '.pid // empty'
}

# niri turns the laptop panel off and on with the lid by itself.
backend_lid_close() { :; }
backend_lid_open() { :; }

backend_windows() {
  niri msg -j windows | jq -r '.[] | [.id, (.app_id // ""), (.title // "")] | @tsv'
}

backend_focus_window() {
  niri msg action focus-window --id "$1"
}

# --- optional features --------------------------------------------------
# niri has no per-workspace layout, touchpad switch or display mirroring, so
# those features are not defined here and `wm can` says no.

NIRI_TOGGLES=$HOME/.local/state/omarchy/toggles/niri

# gaps and animations are flag files rendered into toggles.kdl by niri-layout-toggle.
niri_flag_feature() { # niri_flag_feature FLAG TOGGLE-NAME ACTION
  local flag=$1 toggle=$2 action=$3 now=on
  [[ -f $NIRI_TOGGLES/$flag ]] && now=off
  case $action in
    can) command -v niri-layout-toggle >/dev/null ;;
    status) echo "$now" ;;
    on | off) [[ $now == "$action" ]] || niri-layout-toggle "$toggle" ;;
  esac
}

feature_gaps() { niri_flag_feature no-gaps gaps "${1:-status}"; }
feature_animations() { niri_flag_feature no-animations animations "${1:-status}"; }

niri_laptop_panel() {
  niri msg -j outputs | jq -r 'keys[] | select(test("^(eDP|LVDS|DSI)-"))' | head -n1
}

feature_laptop_display() {
  local panel
  panel=$(niri_laptop_panel)
  case ${1:-status} in
    can) [[ -n $panel ]] ;;
    status)
      if [[ $(niri msg -j outputs | jq -r --arg o "$panel" '.[$o].logical') != null ]]; then echo on; else echo off; fi
      ;;
    on) niri msg output "$panel" on ;;
    off)
      [[ $(niri msg -j outputs | jq 'length') -gt 1 ]] || die "no other screen is on; keeping the laptop display lit"
      niri msg output "$panel" off
      ;;
  esac
}

# Where each kind of setting is edited. Screens come from the shared monitors.toml (wm-sync).
feature_config() {
  case ${1:-main} in
    can) return 0 ;;
    main) echo "$HOME/.config/niri/config.kdl" ;;
    binds) echo "$HOME/.config/niri/binds" ;;
    input) echo "$HOME/.config/niri/settings/input.kdl" ;;
    monitors) echo "$HOME/.config/wm/monitors.toml" ;;
    *) die "unknown config '${1:-}' (main binds input monitors)" ;;
  esac
}
