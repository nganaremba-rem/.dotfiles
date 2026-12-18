# shellcheck shell=bash
# Helpers shared by the wm backends. Sourced by `wm`, never run on its own.
#
# A backend (hypr.sh, niri.sh, mango.sh) is one file per compositor and must
# define exactly these functions (eight). A compositor that handles the lid by itself
# defines the two lid functions as `:` (do nothing).
#
#   backend_dpms_off         screens off (power save); the outputs must stay alive
#   backend_dpms_on          screens on
#   backend_focused_output   print the name of the focused output
#   backend_focused_pid      print the PID of the process that owns the focused window
#                            (print nothing when no window is focused)
#   backend_lid_close        the lid was closed
#   backend_lid_open         the lid was opened
#   backend_windows          print every window as "id<TAB>app id<TAB>title", one per line
#   backend_focus_window ID  focus the window whose id `backend_windows` printed
#
# Adding a compositor = add <name>.sh with those eight functions and teach
# `detect` in `wm` how to recognise it. `wm self-test` checks the contract.

die() {
  echo "wm: $*" >&2
  exit 1
}

# "open" or "closed", from the ACPI lid switch. Empty when the machine has no lid.
lid_state() {
  local file
  for file in /proc/acpi/button/lid/*/state; do
    [[ -r $file ]] && awk '{print $2}' "$file" && return 0
  done
  return 0
}
