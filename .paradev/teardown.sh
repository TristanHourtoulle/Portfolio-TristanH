#!/usr/bin/env bash
# Stops the dev server of this workspace before Paradev removes it.
#
# setup.sh starts no long-running process, so the only thing to clean up is a
# Next.js dev server left behind by run.sh: scripts/next-port.mjs launches it
# in its own session, so it can outlive the terminal that started it.
#
# Processes are matched on this workspace's absolute path, never on a shared
# name, so servers of other workspaces and projects are left alone.
set -uo pipefail
cd "$(dirname "$0")/.."

WORKSPACE_PATH="$(pwd -P)"
NEXT_BIN_MARKER="$WORKSPACE_PATH/node_modules/"
STOP_TIMEOUT_SECONDS=5

log() {
  printf '[paradev:teardown] %s\n' "$*"
}

process_cwd() {
  lsof -a -d cwd -p "$1" -Fn 2>/dev/null | sed -n 's/^n//p' | head -n 1
}

# Prints the PIDs of the Next.js processes that belong to this workspace: the
# `next dev` / `next start` CLI launched from its node_modules, and any
# `next-server` worker whose working directory is this workspace.
find_dev_server_pids() {
  local pid command
  while read -r pid command; do
    case "$command" in
      *"$NEXT_BIN_MARKER"*"/next/dist/bin/next "*)
        echo "$pid"
        ;;
      next-server*)
        if [ "$(process_cwd "$pid")" = "$WORKSPACE_PATH" ]; then
          echo "$pid"
        fi
        ;;
    esac
  done < <(ps -axo pid=,command=)
}

signal_pids() {
  local signal="$1" pid
  shift
  for pid in "$@"; do
    kill "-$signal" "$pid" 2>/dev/null || true
  done
}

any_alive() {
  local pid
  for pid in "$@"; do
    if kill -0 "$pid" 2>/dev/null; then
      return 0
    fi
  done
  return 1
}

pids=()
while read -r pid; do
  pids+=("$pid")
done < <(find_dev_server_pids)

if [ "${#pids[@]}" -eq 0 ]; then
  log "no dev server running for this workspace"
  exit 0
fi

log "stopping dev server (pids: ${pids[*]})"
signal_pids TERM "${pids[@]}"

waited=0
while any_alive "${pids[@]}" && [ "$waited" -lt $((STOP_TIMEOUT_SECONDS * 10)) ]; do
  sleep 0.1
  waited=$((waited + 1))
done

if any_alive "${pids[@]}"; then
  log "dev server did not stop within ${STOP_TIMEOUT_SECONDS}s, forcing it"
  signal_pids KILL "${pids[@]}"
fi

log "dev server stopped"
exit 0
