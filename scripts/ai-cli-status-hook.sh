#!/usr/bin/env bash
# AI CLI 状态 → tmux 窗口名即时更新
# 被 Claude/Codex hooks 调用，直接 rename-window，无中间缓存。
set -euo pipefail

cli="${1:-}"
[[ -n "$cli" && -n "${TMUX:-}" ]] || exit 0

input="$(cat)"
event="$(jq -r '.hook_event_name // .hookEventName // empty' <<<"$input")"
[[ -n "$event" ]] || exit 0

pane_target="${TMUX_PANE:-}"
if [[ -z "$pane_target" ]]; then
  pane_tty="$(tty 2>/dev/null || true)"
  if [[ -n "$pane_tty" && "$pane_tty" != "not a tty" ]]; then
    pane_target="$(tmux list-panes -a -F '#{pane_id} #{pane_tty}' 2>/dev/null | awk -v tty="$pane_tty" '$2 == tty { print $1; exit }')"
  fi
fi

display_for_pane() {
  local format="$1"
  if [[ -n "$pane_target" ]]; then
    tmux display-message -p -t "$pane_target" "$format" 2>/dev/null || true
  else
    tmux display-message -p "$format" 2>/dev/null || true
  fi
}

win_id="$(display_for_pane '#{window_id}')"
[[ -n "$win_id" ]] || exit 0

# ===== 核心：忙碌时接管窗口名，空闲时恢复自动命名 =====
rename_window() {
  local state="$1" icon=""
  case "$state" in
    busy)      case "$cli" in claude) icon="✻ ";; codex) icon="◈ ";; gemini) icon="◎ ";; opencode) icon="⬡ ";; *) icon="✻ ";; esac ;;
    attention) icon="!! " ;;
    error)     icon="✗ " ;;
  esac

  local pane_path pane_dir
  pane_path="$(display_for_pane '#{pane_current_path}')"
  pane_dir="${pane_path%/}"; pane_dir="${pane_dir##*/}"
  [[ ${#pane_dir} -le 10 ]] || pane_dir="${pane_dir:0:7}..."

  tmux set-option -w -t "$win_id" automatic-rename off 2>/dev/null || true
  tmux set-option -w -t "$win_id" allow-rename off 2>/dev/null || true
  tmux rename-window -t "$win_id" "${icon}[${cli}:${pane_dir}]" 2>/dev/null || true
}

idle_window() {
  local pane_path pane_dir
  pane_path="$(display_for_pane '#{pane_current_path}')"
  pane_dir="${pane_path%/}"; pane_dir="${pane_dir##*/}"
  [[ ${#pane_dir} -le 10 ]] || pane_dir="${pane_dir:0:7}..."

  tmux set-option -w -t "$win_id" automatic-rename off 2>/dev/null || true
  tmux set-option -w -t "$win_id" allow-rename off 2>/dev/null || true
  tmux rename-window -t "$win_id" "[${cli}:${pane_dir}]" 2>/dev/null || true
}

restore_window() {
  local rename_format restored_name
  rename_format="$(tmux show-options -wqv -t "$win_id" automatic-rename-format 2>/dev/null || true)"
  if [[ -n "$rename_format" ]]; then
    restored_name="$(tmux display-message -p -t "$win_id" "$rename_format" 2>/dev/null || true)"
    [[ -n "$restored_name" ]] && tmux rename-window -t "$win_id" "$restored_name" 2>/dev/null || true
  fi
  tmux set-option -w -t "$win_id" allow-rename on 2>/dev/null || true
  tmux set-option -w -t "$win_id" automatic-rename on 2>/dev/null || true
}

# ===== 事件分发 =====
tool_name="$(jq -r '.tool_name // .toolName // empty' <<<"$input")"

# 通用事件（所有 CLI 共享的模式）
case "$event" in
  SessionStart)  idle_window; exit 0 ;;
  SessionEnd)    restore_window; exit 0 ;;
esac

# CLI 特定事件
case "$cli:$event" in
  # ----- 用户提交 → busy -----
  *:UserPromptSubmit)
    rename_window "busy" ;;

  # ----- 工具执行中 → busy -----
  claude:SubagentStart|claude:TaskCreated)
    rename_window "busy" ;;
  *:PostToolUse)
    rename_window "busy" ;;
  claude:SubagentStop|claude:TaskCompleted|claude:ElicitationResult)
    rename_window "busy" ;;

  # ----- 等待用户/本轮结束 → 恢复自动命名 -----
  *:PermissionRequest|*:Elicitation|*:PermissionDenied)
    rename_window "attention" ;;
  *:Stop)
    idle_window ;;

  # ----- 错误后也恢复自动命名，避免窗口名长期停在错误态 -----
  *:StopFailure)
    restore_window ;;

  # ----- 工具开始（按 CLI 过滤） -----
  claude:PreToolUse)
    case "$tool_name" in Bash|Edit|Write|MultiEdit|Agent|Task) rename_window "busy" ;; esac ;;
  codex:PreToolUse)
    case "$tool_name" in Bash|Write|Edit) rename_window "busy" ;; esac ;;
  gemini:PreToolUse)
    case "$tool_name" in Bash|Edit|Write|Agent) rename_window "busy" ;; esac ;;
  opencode:PreToolUse)
    case "$tool_name" in bash|write|edit|multi_edit|file|patch) rename_window "busy" ;; esac ;;
esac

exit 0
