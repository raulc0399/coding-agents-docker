#!/usr/bin/env bash
set -euo pipefail

if tmux has-session -t =pi 2>/dev/null; then
  exec tmux -u attach -t =pi
fi

config_directory="${HOME}/.pi/agent"

# Pi updates only the named servers and preserves unrelated user configuration.
pi mcp add prism -- prism mcp
pi mcp add host_mcp \
  --url http://host.docker.internal:7331/mcp \
  --bearer-token-env-var HOST_MCP_TOKEN

provider=$(jq -r '.defaultProvider // empty' "${config_directory}/settings.json" 2>/dev/null || true)
if [[ -n "${provider}" ]]; then
  readiness=$(pi auth check --provider "${provider}" 2>&1 || true)
  printf 'Pi provider %s: %s\n' "${provider}" "${readiness}"
fi

exec tmux -u new -A -s pi pi --tui-mode regular
