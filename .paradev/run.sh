#!/usr/bin/env bash
# Starts the Next.js dev server for this workspace.
#
# Each workspace asks for its own port, derived from its path, so parallel
# workspaces do not race for the same one and a given workspace keeps the same
# URL across restarts. scripts/next-port.mjs probes the port and moves to the
# next free one if it is taken.
set -euo pipefail
cd "$(dirname "$0")/.."

PORT_RANGE_START=4300
PORT_RANGE_SIZE=500

if [ ! -d node_modules ]; then
  ./.paradev/setup.sh
fi

if [ -z "${PORT:-}" ]; then
  path_hash="$(printf '%s' "$(pwd -P)" | cksum | cut -d ' ' -f 1)"
  PORT=$((PORT_RANGE_START + path_hash % PORT_RANGE_SIZE))
fi
export PORT

exec pnpm dev
