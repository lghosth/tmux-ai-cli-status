#!/usr/bin/env bash
# Install the tmux configuration needed by tmux-ai-cli-status.
# The script is intentionally idempotent: it writes a managed conf.d file and
# appends one source-file block to the user's main tmux.conf when missing.
set -euo pipefail

tmux_config="${TMUX_CONFIG:-$HOME/.config/tmux/tmux.conf}"
tmux_config_dir="$(dirname "$tmux_config")"
managed_config="${AI_CLI_TMUX_STATUS_CONF:-$tmux_config_dir/conf.d/ai-cli-status.conf}"
managed_config_dir="$(dirname "$managed_config")"

mkdir -p "$tmux_config_dir" "$managed_config_dir"
touch "$tmux_config"

cat >"$managed_config" <<'TMUX_CONF'
# AI CLI tmux window label integration
# Managed by tmux-ai-cli-status. Edit the source project if you need changes.

# Optional: highlight Claude Code / opencode panes when focused.
is_claude="ps -o comm= -t '#{pane_tty}' 2>/dev/null | grep -q claude"
is_opencode="ps -o comm= -t '#{pane_tty}' 2>/dev/null | grep -q opencode"
set-hook -g pane-focus-in "if-shell \"$is_claude\" 'set -p pane-border-style fg=#b4befe; set -p pane-active-border-style fg=#b4befe,bold' \; if-shell \"$is_opencode\" 'set -p pane-border-style fg=#a6e3a1; set -p pane-active-border-style fg=#a6e3a1,bold' \; run-shell -b '$HOME/.config/tmux/scripts/ai-cli-restore-if-stale.sh \"#{pane_id}\"'"
set-hook -g pane-focus-out "if-shell \"$is_claude\" 'set -p pane-border-style default; set -p pane-active-border-style default' \; if-shell \"$is_opencode\" 'set -p pane-border-style default; set -p pane-active-border-style default'"

# Lazy cleanup for stale AI CLI labels.
set-hook -g window-pane-changed "run-shell -b '$HOME/.config/tmux/scripts/ai-cli-restore-if-stale.sh \"#{pane_id}\"'"
set-hook -g pane-exited "run-shell -b '$HOME/.config/tmux/scripts/ai-cli-restore-if-stale.sh \"#{window_id}\"'"
set-hook -g pane-died "run-shell -b '$HOME/.config/tmux/scripts/ai-cli-restore-if-stale.sh \"#{window_id}\"'"
TMUX_CONF

source_line="source-file -q \"$managed_config\""
if ! grep -Fqx "$source_line" "$tmux_config"; then
  cat >>"$tmux_config" <<TMUX_CONF

# tmux-ai-cli-status: begin
$source_line
# tmux-ai-cli-status: end
TMUX_CONF
fi

if command -v tmux >/dev/null 2>&1 && tmux info >/dev/null 2>&1; then
  tmux source-file "$tmux_config"
  reload_status="reloaded active tmux server"
else
  reload_status="tmux server not running; reload later with: tmux source-file '$tmux_config'"
fi

cat <<MSG
Initialized tmux AI CLI status config.

Main config:    $tmux_config
Managed config: $managed_config
Status:         $reload_status
MSG
