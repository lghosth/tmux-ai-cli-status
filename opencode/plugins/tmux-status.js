import { readFileSync } from "node:fs";

const HOOK_SCRIPT = `${process.env.HOME}/.config/tmux/scripts/ai-cli-status-hook.sh`;
let lastState = "";
let idleTimer;
let idleSince = 0;
function tmuxEnv() {
  let tmux = process.env.TMUX || process.env.OPENCODE_TMUX;
  let tmuxPane = process.env.TMUX_PANE || process.env.OPENCODE_TMUX_PANE;

  if (!tmux) {
    try {
      const uid = typeof process.getuid === "function" ? process.getuid() : "";
      const fallback = JSON.parse(readFileSync(`/tmp/opencode-tmux-env-${uid}.json`, "utf8"));
      tmux = fallback.tmux || "";
      tmuxPane = fallback.tmuxPane || "";
    } catch {
      // No tmux fallback available.
    }
  }

  return { tmux, tmuxPane };
}

function hook(eventName, toolName = "") {
  const { tmux, tmuxPane } = tmuxEnv();
  if (!tmux) {
    return;
  }


  const input = JSON.stringify({
    hook_event_name: eventName,
    tool_name: toolName,
  });

  try {
    Bun.spawn({
      cmd: ["bash", "-lc", 'printf %s "$OPENCODE_TMUX_HOOK_INPUT" | "$OPENCODE_TMUX_HOOK_SCRIPT" opencode'],
      stdout: "ignore",
      stderr: "ignore",
      env: {
        ...process.env,
        TMUX: tmux,
        OPENCODE_TMUX_HOOK_INPUT: input,
        OPENCODE_TMUX_HOOK_SCRIPT: HOOK_SCRIPT,
        ...(tmuxPane ? { TMUX_PANE: tmuxPane } : {}),
      },
    });
  } catch {
    // Never let tmux status updates affect opencode itself.
  }
}

function setBusy() {
  if (idleSince && Date.now() - idleSince < 750) return;
  idleSince = 0;
  if (idleTimer) clearTimeout(idleTimer);
  if (lastState !== "busy") {
    lastState = "busy";
    hook("UserPromptSubmit");
  }
}

function setIdle() {
  if (idleTimer) clearTimeout(idleTimer);
  idleSince = Date.now();
  lastState = "idle";
  hook("Stop");
}

function statusType(event) {
  return event.properties?.status?.type || event.properties?.status || event.status?.type || event.status || "";
}

const BUSY_TOOLS = new Set([
  "bash",
  "write",
  "edit",
  "multi_edit",
  "file",
  "patch",
  "apply_patch",
]);

export const TmuxStatusPlugin = async () => {
  setIdle();

  return {
    event: async ({ event }) => {
      switch (event.type) {
        case "session.created":
          setIdle();
          break;
        case "session.idle":
          setIdle();
          break;
        case "session.error":
          hook("StopFailure");
          break;
        case "session.status":
          if (statusType(event) === "idle") setIdle();
          else setBusy();
          break;
        case "message.updated":
        case "message.part.updated":
        case "message.part.delta":
          setBusy();
          break;
        case "permission.replied":
          setBusy();
          break;
      }
    },

    "chat.message": async () => {
      setBusy();
    },

    "tool.execute.before": async (input) => {
      if (BUSY_TOOLS.has(input.tool)) hook("PreToolUse", input.tool);
      else setBusy();
    },

    "tool.execute.after": async (input) => {
      if (BUSY_TOOLS.has(input.tool)) hook("PostToolUse", input.tool);
      else setBusy();
    },
  };
};

export default TmuxStatusPlugin;
