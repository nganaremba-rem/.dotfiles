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

backend_focused_pid() {
  hyprctl activewindow -j | jq -r '.pid // empty'
}

# Hyprland binds the lid switch itself.
backend_lid_close() { :; }
backend_lid_open() { :; }

backend_windows() {
  hyprctl -j clients | jq -r '.[] | select(.mapped) | [.address, .class, .title] | @tsv'
}

backend_focus_window() {
  hyprctl dispatch focuswindow "address:$1" >/dev/null
}

# --- optional features --------------------------------------------------
# Hyprland keeps its own toggle state, so these call the scripts the shell
# ships (UNTESTED here: written on a machine that does not run Hyprland).

UPSTREAM_BIN=${OMARCHY_PATH:-$HOME/.local/share/shell-v45}/bin
HYPR_TOGGLES=$HOME/.local/state/omarchy/toggles/hypr

upstream() { # upstream SCRIPT [ARGS]: run the shipped script, never a stand-in of the same name
  local script=$1
  shift
  "$UPSTREAM_BIN/$script" "$@"
}

hypr_flag_on() { upstream omarchy-hyprland-toggle-enabled "$1"; }

feature_gaps() {
  local now=on
  hypr_flag_on window-no-gaps && now=off
  case ${1:-status} in
    can) [[ -x $UPSTREAM_BIN/omarchy-hyprland-window-gaps-toggle ]] ;;
    status) echo "$now" ;;
    on | off) [[ $now == "$1" ]] || upstream omarchy-hyprland-window-gaps-toggle ;;
  esac
}

feature_animations() {
  local now=on
  hypr_flag_on no-animations && now=off
  case ${1:-status} in
    can) [[ -x $UPSTREAM_BIN/omarchy-toggle-animations ]] ;;
    status) echo "$now" ;;
    on | off) [[ $now == "$1" ]] || upstream omarchy-toggle-animations ;;
  esac
}

feature_laptop_display() {
  local now=on
  hypr_flag_on internal-monitor-disable && now=off
  case ${1:-status} in
    can) hyprctl monitors all -j | jq -e 'any(.[]; .name | test("^(eDP|LVDS|DSI)-"))' >/dev/null ;;
    status) echo "$now" ;;
    on | off) [[ $now == "$1" ]] || upstream omarchy-hyprland-monitor-internal toggle ;;
  esac
}

feature_touchpad() {
  local now=on
  [[ -f $HYPR_TOGGLES/touchpad-disabled-name ]] && now=off
  case ${1:-status} in
    can) hyprctl devices -j | jq -e '(.mice | length) > 0' >/dev/null ;;
    status) echo "$now" ;;
    on | off) [[ $now == "$1" ]] || upstream omarchy-toggle-touchpad ;;
  esac
}

feature_mirror() {
  local now=off
  hypr_flag_on internal-monitor-mirror && now=on
  case ${1:-status} in
    can) feature_laptop_display can && [[ $(hyprctl monitors -j | jq length) -gt 1 ]] ;;
    status) echo "$now" ;;
    on | off) [[ $now == "$1" ]] || upstream omarchy-hyprland-monitor-internal-mirror toggle ;;
  esac
}

feature_layout() {
  case ${1:-get} in
    can) [[ -x $UPSTREAM_BIN/omarchy-hyprland-workspace-layout-default ]] ;;
    list) printf '%s\n' tiling scrolling ;;
    get)
      case $(upstream omarchy-hyprland-workspace-layout-default) in
        dwindle) echo tiling ;;
        *) upstream omarchy-hyprland-workspace-layout-default ;;
      esac
      ;;
    set)
      case ${2:-} in
        tiling) upstream omarchy-hyprland-workspace-layout-default dwindle ;;
        scrolling) upstream omarchy-hyprland-workspace-layout-default scrolling ;;
        *) die "unknown layout '${2:-}' (tiling scrolling)" ;;
      esac
      ;;
    next) die "layout next is not supported on Hyprland" ;;
  esac
}

# Where each kind of setting is edited. Screens come from the shared monitors.toml (wm-sync).
feature_config() {
  case ${1:-main} in
    can) return 0 ;;
    main | binds) echo "$HOME/.config/hypr/hyprland.conf" ;;
    input) echo "$HOME/.config/hypr/input.conf" ;;
    monitors) echo "$HOME/.config/wm/monitors.toml" ;;
    *) die "unknown config '${1:-}' (main binds input monitors)" ;;
  esac
}
