# Guide for AI agents working in ~/.dotfiles

This is one person's Arch Linux desktop. Three Wayland compositors (niri, mango,
Hyprland) and four terminals (foot, kitty, alacritty, ghostty) share one setup.
`README.md` is for humans; this file is the short version for you. Read it first.

## The rules

1. **Every top-level folder is one program** (a GNU Stow package). Its contents mirror `$HOME`:
   `foot/.config/foot/foot.ini` is `~/.config/foot/foot.ini`. Edit either path; it is the same file.
   `setup/` and `archive/` are not packages. `setup/stow-packages.txt` lists the packages.
2. **Shared settings live in one place: `wm/.config/wm/*.toml`.** Never edit a generated file.
3. **Names are neutral and say what a thing does** (`wm`, `wm-idle`, `wm-sync`, `mango-from-niri`).
   Never name anything you create "omarchy-…": this is not Omarchy. The shell checkout in
   `~/.local/share/omarchy-quattro` is someone else's project plus patches; its own names stay.
4. **Only `wm` knows which compositor is running.** Scripts call `wm`; they never call
   `hyprctl`, `niri msg` or `mmsg` themselves.
5. Commits are small and about one thing. Do not push. Do not touch `/etc` or greetd unless asked.

## Change X → edit Y → run Z

| To change | Edit | Then run |
|---|---|---|
| Default apps (`$WM_TERMINAL`, `$WM_BROWSER`, …) | `wm/.config/wm/apps.toml` | `wm-sync` |
| Screens: mode, position | `wm/.config/wm/monitors.toml` | `wm-sync` |
| Programs started at login | `wm/.config/wm/autostart.toml` | `wm-sync` |
| Terminal font, size, padding, opacity | `wm/.config/wm/terminal.toml` | `wm-sync` |
| Keybindings, window rules, layout, animations (niri, and so mango) | `niri/.config/niri/` | `mango-from-niri --write` |
| mango-only keys | `mango/.config/mango/bind.tail.conf` | `mango-from-niri --write` |
| Hyprland keys and rules | `hypr/.config/hypr/hyprland.conf` | nothing |
| Idle and lock timing | `wm/.local/bin/wm-idle` | nothing |
| Something compositor-specific in a script | the backend in `wm/.local/lib/wm/<name>.sh` | `wm self-test` |
| Sounds when an AI agent is blocked/done or a long command ends | `agent-sound/.local/bin/agent-sound` (hooks: `~/.claude/settings.json`, `~/.codex/config.toml`, `agent-sound/.config/agent-sound/zsh.zsh`) | `agent-sound self-test` |

`wm-sync` writes the generated files, links them into `$HOME` and refreshes mango.
`wm-sync --check` changes nothing and exits 1 if a generated file is out of date.
Both are safe to repeat.

## Generated files (do not edit by hand)

| Generated file | From |
|---|---|
| `niri/.config/niri/settings/apps.kdl`, `settings/startup.kdl`, `dms/outputs.kdl` | `wm-sync` |
| `hypr/.config/hypr/wm-generated.conf` | `wm-sync` |
| `foot/…/wm-generated.ini`, `kitty/…/wm-generated.conf`, `alacritty/…/wm-generated.toml`, `ghostty/…/wm-generated.conf` | `wm-sync` |
| `mango/.config/mango/{bind,env,monitor,rules}.conf`, `autostart.sh`, `keybinds.tsv` | `mango-from-niri` (reads the niri files) |
| `niri/.config/niri/dms/*` except `outputs.kdl`, `theme.kdl`, `toggles.kdl` | the DMS panel / theme system |

Colours come from the theme system, not from `wm`.

## How wm works

`wm/.local/bin/wm` detects the compositor (`HYPRLAND_INSTANCE_SIGNATURE` → hypr,
`NIRI_SOCKET=mango-shim` → mango, other `NIRI_SOCKET` → niri), loads
`wm/.local/lib/wm/<name>.sh`, and calls one function. Each backend must define the six
functions listed in `common.sh`. To add an action, add a function to all three backends and the
contract list, then run `wm self-test`. Exit code 1 = it failed, 2 = it was called wrongly.

## Check your work (all of these are safe)

```bash
wm self-test && wm-sync --check          # contract and generated files
shellcheck -x -P SCRIPTDIR wm/.local/bin/wm wm/.local/bin/wm-idle wm/.local/lib/wm/*.sh
niri validate                            # niri config
mango -p -c ~/.config/mango/config.conf  # mango config: prints errors, nothing when valid
foot --check-config                      # foot
ghostty +validate-config                 # ghostty
```

## Do NOT

- **Run a compositor or terminal binary to "validate" it.** `Hyprland --verify-config` hangs and
  writes a stock `~/.config/hypr/hyprland.lua`, which Hyprland 0.57 prefers over `hyprland.conf`
  and so replaces the real config. `alacritty --print-events` opens a window. Use the checks above.
- **Blank a screen with `wlr-randr --output X --off`.** It removes the output from Wayland; after
  resume the lock screen has nothing to draw on (black screen). Use `wm dpms off|on`.
- Edit `niri/.config/niri/dms/outputs.kdl` or use the DMS display settings: `monitors.toml` owns it.
- Use `NIRI_*` names for new variables. App defaults are `WM_*`; only `NIRI_SOCKET` keeps its name.
- Assume zsh splits `$VAR` into words (it does not) or that an unmatched glob is empty (it aborts).

## Known limits

- **Keybindings and window rules are not neutral yet.** niri's files are the source; mango is
  generated from them; Hyprland's are hand-written. A neutral format needs an action mapping for
  each compositor and a real login to test it.
- Only mango can be tested from inside an agent session. niri and Hyprland changes need the
  owner to log in once and check.
- `wezterm/` has colours only; it takes no part in `terminal.toml`.
