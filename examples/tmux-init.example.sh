#!/usr/bin/env bash
# Example tmux initialization flow after cloning this repository.
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

"$repo_dir/install.sh"
"$repo_dir/scripts/ai-cli-tmux-init.sh"

cat <<'MSG'

tmux-ai-cli-status is now wired into tmux.

To initialize a non-default tmux.conf path, run for example:

  TMUX_CONFIG="$HOME/.tmux.conf" scripts/ai-cli-tmux-init.sh

MSG
