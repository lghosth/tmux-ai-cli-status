#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$HOME/.config/tmux/scripts"
cp "$repo_dir/scripts/ai-cli-status-hook.sh" "$HOME/.config/tmux/scripts/"
cp "$repo_dir/scripts/ai-cli-restore-if-stale.sh" "$HOME/.config/tmux/scripts/"
cp "$repo_dir/scripts/ai-cli-tmux-init.sh" "$HOME/.config/tmux/scripts/"
chmod +x "$HOME/.config/tmux/scripts/ai-cli-status-hook.sh" \
  "$HOME/.config/tmux/scripts/ai-cli-restore-if-stale.sh" \
  "$HOME/.config/tmux/scripts/ai-cli-tmux-init.sh"

mkdir -p "$HOME/.config/opencode/plugins"
cp "$repo_dir/opencode/plugins/tmux-status.js" "$HOME/.config/opencode/plugins/"

cat <<MSG
Installed tmux AI CLI status scripts.

Next steps:
1. Initialize tmux config: ~/.config/tmux/scripts/ai-cli-tmux-init.sh
2. Enable Codex hooks with [features].codex_hooks = true in ~/.codex/config.toml
3. Copy or merge examples/codex-hooks.json into ~/.codex/hooks.json
4. Merge examples/claude-settings-hooks.json hooks into ~/.claude/settings.json
5. Or manually merge examples/tmux.conf.snippet if you do not want the init script
MSG
