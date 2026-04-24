# tmux-ai-cli-status

Show AI CLI state in tmux window labels for Codex, Claude Code, and opencode.

This repository extracts only the reusable hook scripts and example config. It does not require sharing your whole `tmux.conf`, `~/.codex`, or `~/.claude` setup.

## What It Shows

| State | Codex | Claude Code | opencode |
| --- | --- | --- | --- |
| Idle / started | `[codex:repo]` | `[claude:repo]` | `[opencode:repo]` |
| Busy / generating | `◈ [codex:repo]` | `✻ [claude:repo]` | `⬡ [opencode:repo]` |
| Permission / attention | `!! [codex:repo]` | `!! [claude:repo]` | Not used |

Directory names are derived from the triggering tmux pane's current path and truncated when long.

## Files

```text
scripts/
  ai-cli-status-hook.sh          # Main hook: CLI event JSON -> tmux rename-window
  ai-cli-restore-if-stale.sh     # Lazy cleanup for stale AI labels
opencode/plugins/
  tmux-status.js                 # opencode plugin -> main hook events
examples/
  tmux.conf.snippet              # tmux hooks to add manually
  codex-hooks.json               # Example ~/.codex/hooks.json
  claude-settings-hooks.json     # hooks block to merge into ~/.claude/settings.json
  opencode.json                  # Minimal opencode config schema example
install.sh                       # Copies scripts/plugins, does not overwrite main configs
```

## Install

```bash
git clone <your-repo-url> tmux-ai-cli-status
cd tmux-ai-cli-status
./install.sh
```

Then merge the examples manually:

```bash
cat examples/tmux.conf.snippet >> ~/.config/tmux/tmux.conf
```

Reload tmux:

```bash
tmux source-file ~/.config/tmux/tmux.conf
```

## Codex Setup

Enable hooks in `~/.codex/config.toml`:

```toml
[features]
codex_hooks = true
```

Copy or merge the example hooks:

```bash
cp examples/codex-hooks.json ~/.codex/hooks.json
```

If you already have Codex hooks, merge the `hooks` object instead of overwriting the file.

## Claude Code Setup

Merge the `hooks` object from `examples/claude-settings-hooks.json` into `~/.claude/settings.json`.

Do not overwrite your whole Claude settings file unless it only contains hooks.

## opencode Setup

`install.sh` copies the plugin to:

```bash
~/.config/opencode/plugins/tmux-status.js
```

The plugin calls the shared tmux hook script. It does not write debug logs.

If opencode's plugin runtime cannot see `TMUX` / `TMUX_PANE`, you may need a small local wrapper that exports those values before launching opencode. This repository intentionally does not install such a wrapper by default because real binary paths vary by machine.

## Lazy Cleanup

This project does not wrap Codex or Claude Code. That keeps startup simple, but it also means `Ctrl+C` exits are not restored instantly by a wrapper.

Instead, `examples/tmux.conf.snippet` wires a lazy cleanup script into tmux hooks:

- `pane-focus-in`
- `window-pane-changed`
- `pane-exited`
- `pane-died`

When a tmux window still has an AI label but no AI CLI process remains in that window, the cleanup script restores `automatic-rename` and `allow-rename`.

## Manual Test

Inside a tmux pane:

```bash
printf '{"hook_event_name":"SessionStart"}\n' | ~/.config/tmux/scripts/ai-cli-status-hook.sh codex
printf '{"hook_event_name":"UserPromptSubmit"}\n' | ~/.config/tmux/scripts/ai-cli-status-hook.sh codex
printf '{"hook_event_name":"PermissionRequest"}\n' | ~/.config/tmux/scripts/ai-cli-status-hook.sh codex
printf '{"hook_event_name":"Stop"}\n' | ~/.config/tmux/scripts/ai-cli-status-hook.sh codex
```

## Known Limitations

- Codex startup labels depend on Codex emitting `SessionStart`; this may not happen immediately on TUI open.
- Without wrappers, `Ctrl+C` from a CLI back to the same shell pane is not an instant restore point.
- Multiple AI CLIs in different panes of the same tmux window compete for the same window label.
- opencode may need a local wrapper if its plugin runtime loses tmux environment variables.
- tmux socket permission restrictions can prevent hook scripts from renaming windows.

## Uninstall

Remove the copied files and manually delete the snippet/hooks you merged:

```bash
rm -f ~/.config/tmux/scripts/ai-cli-status-hook.sh
rm -f ~/.config/tmux/scripts/ai-cli-restore-if-stale.sh
rm -f ~/.config/opencode/plugins/tmux-status.js
```
