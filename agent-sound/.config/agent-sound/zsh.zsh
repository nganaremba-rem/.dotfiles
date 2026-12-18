# agent-sound: sound when a long command ends. Sourced from ~/.zshrc.
# AGENT_SOUND_CMD_SECS = shortest command that counts (default 20).
zmodload zsh/datetime
typeset -g _as_t0= _as_cmd=
_as_pre() { _as_t0=$EPOCHSECONDS; _as_cmd=$1 }
_as_post() {
  local rc=$?
  [[ -n $_as_t0 ]] || return
  local secs=$(( EPOCHSECONDS - _as_t0 ))
  _as_t0=
  (( secs >= ${AGENT_SOUND_CMD_SECS:-20} )) || return
  # Interactive programs end when you quit them; agents have their own hooks.
  case ${_as_cmd[(w)1]} in
    nvim|vim|vi|less|man|ssh|htop|btop|top|tmux|herdr|claude|codex|gemini|fzf|yazi|lazygit|mpv|watch|ranger) return ;;
  esac
  local event=done; (( rc == 0 )) || event=failed
  agent-sound $event --agent shell --text "${_as_cmd:0:60} (${secs}s)" &!
}
add-zsh-hook preexec _as_pre
precmd_functions=(_as_post $precmd_functions)   # first, so $? is still the command's
