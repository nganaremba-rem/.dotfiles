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

backend_focused_pid() {
  mmsg get focusing-client 2>/dev/null | jq -r '.pid // empty'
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

# --- windows ------------------------------------------------------------

backend_windows() {
  mmsg get all-clients | jq -r '.clients[] | [.id, (.appid // ""), (.title // "")] | @tsv'
}

backend_focus_window() {
  mmsg dispatch focusid "client,$1" >/dev/null
}

# --- optional features --------------------------------------------------
# mango has no dispatch that *sets* gaps, animations or the touchpad, but its
# config does. These settings live in one small file that config.conf loads
# last (`source-optional=~/.local/state/wm/mango-overrides.conf`); removing a
# line restores the value from config.conf. After a change, reload_config.

MANGO_OVERRIDES=${XDG_STATE_HOME:-$HOME/.local/state}/wm/mango-overrides.conf

override_get() {
  [[ -f $MANGO_OVERRIDES ]] || return 0
  sed -n "s/^$1=//p" "$MANGO_OVERRIDES" | tail -n1
}

override_unset() {
  local key
  [[ -f $MANGO_OVERRIDES ]] || return 0
  for key in "$@"; do
    sed -i "/^$key=/d" "$MANGO_OVERRIDES"
  done
}

override_set() { # override_set KEY VALUE [KEY VALUE ...]
  mkdir -p "$(dirname "$MANGO_OVERRIDES")"
  while (($#)); do
    override_unset "$1"
    echo "$1=$2" >>"$MANGO_OVERRIDES"
    shift 2
  done
}

override_apply() {
  mmsg dispatch reload_config >/dev/null
}

feature_gaps() {
  case ${1:-status} in
    can) return 0 ;;
    status) [[ -n $(override_get gappih) ]] && echo off || echo on ;;
    off) override_set gappih 0 gappiv 0 gappoh 0 gappov 0 && override_apply ;;
    on) override_unset gappih gappiv gappoh gappov && override_apply ;;
  esac
}

feature_animations() {
  case ${1:-status} in
    can) return 0 ;;
    status) [[ $(override_get animations) == 0 ]] && echo off || echo on ;;
    off) override_set animations 0 && override_apply ;;
    on) override_unset animations && override_apply ;;
  esac
}

feature_touchpad() {
  case ${1:-status} in
    can) mmsg get all-devices 2>/dev/null | jq -e 'any(.devices[]; .types | index("trackpad"))' >/dev/null ;;
    status) [[ $(override_get disable_trackpad) == 1 ]] && echo off || echo on ;;
    off) override_set disable_trackpad 1 && override_apply ;;
    on) override_unset disable_trackpad && override_apply ;;
  esac
}

# "off" is refused while the laptop panel is the only screen: that would leave
# the session with no output at all.
feature_laptop_display() {
  local panel
  panel=$(laptop_panel)
  case ${1:-status} in
    can) [[ -n $panel ]] ;;
    status) if output_enabled "$panel"; then echo on; else echo off; fi ;;
    off)
      external_screen_on || die "no other screen is on; keeping the laptop display lit"
      mmsg dispatch "disable_monitor,$panel" >/dev/null
      ;;
    on) mmsg dispatch "enable_monitor,$panel" >/dev/null ;;
  esac
}

# Neutral layout name <-> mango layout name.
mango_layout_name() {
  case $1 in
    tiling) echo tile ;;
    scrolling) echo scroller ;;
    grid | monocle | deck) echo "$1" ;;
    *) return 1 ;;
  esac
}

feature_layout() {
  local output index name
  case ${1:-get} in
    can) return 0 ;;
    list) printf '%s\n' tiling scrolling grid monocle ;;
    get)
      output=$(backend_focused_output)
      index=$(mmsg get monitor "$output" | jq -r '.layout_index')
      name=$(mmsg get layouts | jq -r --argjson i "$index" '.layouts[$i].name')
      case $name in
        tile) echo tiling ;;
        scroller) echo scrolling ;;
        *) echo "$name" ;;
      esac
      ;;
    set)
      name=$(mango_layout_name "${2:-}") || die "unknown layout '${2:-}' (tiling scrolling grid monocle)"
      mmsg dispatch "setlayout,$name" >/dev/null
      ;;
    next) mmsg dispatch switch_layout >/dev/null ;;
  esac
}

# Where each kind of setting is edited. Keybindings are generated from niri's
# (mango-from-niri), and screens come from the shared monitors.toml (wm-sync).
feature_config() {
  case ${1:-main} in
    can) return 0 ;;
    main | input) echo "$HOME/.config/mango/config.conf" ;;
    binds) echo "$HOME/.config/niri/binds" ;;
    monitors) echo "$HOME/.config/wm/monitors.toml" ;;
    *) die "unknown config '${1:-}' (main binds input monitors)" ;;
  esac
}
