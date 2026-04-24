#!/usr/bin/env bash
# Restore tmux automatic window naming when an AI CLI label is stale.
# This is a best-effort lazy cleanup for cases where the CLI process has
# already exited but no CLI SessionEnd/StopFailure hook was emitted.
set -euo pipefail

[[ -n "${TMUX:-}" ]] || exit 0

target="${1:-${TMUX_PANE:-}}"
[[ -n "$target" ]] || exit 0

display_for_target() {
  tmux display-message -p -t "$target" "$1" 2>/dev/null || true
}

win_id="$(display_for_target '#{window_id}')"
win_name="$(display_for_target '#{window_name}')"
[[ -n "$win_id" && -n "$win_name" ]] || exit 0

case "$win_name" in
  \[codex:*\]|\[claude:*\]|\[opencode:*\]|\[gemini:*\]|\!\!\ \[codex:*\]|\!\!\ \[claude:*\]|\!\!\ \[opencode:*\]|\!\!\ \[gemini:*\]|◈\ \[codex:*\]|✻\ \[claude:*\]|⬡\ \[opencode:*\]|◎\ \[gemini:*\]|✗\ \[*:*\]) ;;
  *) exit 0 ;;
esac

process_text="$(tmux list-panes -t "$win_id" -F '#{pane_tty}' 2>/dev/null \
  | while IFS= read -r pane_tty; do
      [[ -n "$pane_tty" ]] || continue
      ps -t "$pane_tty" -o comm= -o args= 2>/dev/null || true
    done)"

if printf '%s\n' "$process_text" \
  | grep -qiE '(^|[[:space:]/])codex([[:space:]]|$)|@openai/codex|(^|[[:space:]/])claude([[:space:]]|$)|claude-code|(^|[[:space:]/])opencode([[:space:]]|$)|opencode-ai'; then
  exit 0
fi

rename_format="$(tmux show-options -wqv -t "$win_id" automatic-rename-format 2>/dev/null || true)"
if [[ -n "$rename_format" ]]; then
  restored_name="$(tmux display-message -p -t "$win_id" "$rename_format" 2>/dev/null || true)"
  [[ -n "$restored_name" ]] && tmux rename-window -t "$win_id" "$restored_name" 2>/dev/null || true
fi

tmux set-option -w -t "$win_id" allow-rename on 2>/dev/null || true
tmux set-option -w -t "$win_id" automatic-rename on 2>/dev/null || true
