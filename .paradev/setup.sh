#!/usr/bin/env bash
# Prepares a Paradev workspace: copies untracked local files from the main
# checkout, then installs dependencies. Safe to run again (existing files are
# never overwritten).
set -euo pipefail
cd "$(dirname "$0")/.."

WORKSPACE_PATH="$(pwd -P)"
ROOT_PATH="${SUPERSET_ROOT_PATH:-${PARADEV_ROOT_PATH:-}}"

# Gitignored paths worth carrying into a new workspace, besides `.env*` files.
UNTRACKED_PATHS=("CLAUDE.md" ".claude" ".vercel")
# Entries of a copied directory that must stay in the main checkout.
EXCLUDED_ENTRIES=("worktrees")

log() {
  printf '[paradev:setup] %s\n' "$*"
}

is_excluded() {
  local name="$1" excluded
  for excluded in "${EXCLUDED_ENTRIES[@]}"; do
    if [ "$name" = "$excluded" ]; then
      return 0
    fi
  done
  return 1
}

# Copies one path (relative to the repository root) from the main checkout,
# skipping anything that already exists in this workspace.
copy_from_root() {
  local rel="$1"
  local src="$ROOT_PATH/$rel"

  if [ ! -e "$src" ]; then
    return 0
  fi

  if [ -d "$src" ]; then
    local entry name
    mkdir -p "$rel"
    for entry in "$src"/* "$src"/.[!.]*; do
      [ -e "$entry" ] || continue
      name="$(basename "$entry")"
      if is_excluded "$name"; then
        continue
      fi
      if [ -e "$rel/$name" ]; then
        log "kept existing $rel/$name"
        continue
      fi
      cp -R "$entry" "$rel/$name"
      log "copied $rel/$name"
    done
    return 0
  fi

  if [ -e "$rel" ]; then
    log "kept existing $rel"
    return 0
  fi
  cp "$src" "$rel"
  log "copied $rel"
}

copy_untracked_files() {
  if [ -z "$ROOT_PATH" ] || [ ! -d "$ROOT_PATH" ]; then
    log "SUPERSET_ROOT_PATH is not set, skipping the copy of untracked files"
    return 0
  fi
  if [ "$(cd "$ROOT_PATH" && pwd -P)" = "$WORKSPACE_PATH" ]; then
    log "running in the main checkout, nothing to copy"
    return 0
  fi

  local src rel
  for src in "$ROOT_PATH"/.env*; do
    if [ -f "$src" ]; then
      copy_from_root "$(basename "$src")"
    fi
  done
  for rel in "${UNTRACKED_PATHS[@]}"; do
    copy_from_root "$rel"
  done
}

install_dependencies() {
  if ! command -v pnpm >/dev/null 2>&1; then
    log "pnpm was not found on PATH. Install it (npm install -g pnpm) and run this script again."
    exit 1
  fi
  log "installing dependencies with pnpm $(pnpm --version) on node $(node --version)"
  pnpm install --frozen-lockfile
}

copy_untracked_files
install_dependencies
log "workspace ready. Start the dev server with the Run button or ./.paradev/run.sh"
