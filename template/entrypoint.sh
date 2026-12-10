#!/usr/bin/env bash
# First-boot setup, safe to run on every start (idempotent), then exec CMD.
set -euo pipefail

log() { printf '[devbox] %s\n' "$*" >&2; }

# A fresh bind mount can arrive owned by root; the home must be yours.
if [ "$(stat -c %u "$HOME")" != "$(id -u)" ]; then
  sudo chown "$(id -u):$(id -g)" "$HOME"
fi

# Default dotfiles: copy only what's missing, so your edits are never overwritten.
cp -rn /etc/skel/. "$HOME"/ 2>/dev/null || true
mkdir -p "$HOME/.local/bin"

# Tailscale (optional). State lives on the home volume, so the node keeps its
# name and identity across rebuilds, and Tailscale SSH keeps the same host key.
if [ "${DEVBOX_TAILSCALE:-false}" = "true" ]; then
  if ! command -v tailscaled >/dev/null; then
    log "DEVBOX_TAILSCALE=true but tailscale isn't in the image (INSTALL_TAILSCALE=false?)"
  else
    state="$HOME/.tailscale"
    mkdir -p "$state"
    if ! pgrep -x tailscaled >/dev/null; then
      # A real TUN device gives the whole container tailnet access; without
      # /dev/net/tun (see compose.tailscale.yaml) it falls back to userspace
      # networking, where Tailscale SSH into the box still works.
      tun=()
      [ -c /dev/net/tun ] || tun=(--tun=userspace-networking)
      sudo mkdir -p /var/run/tailscale
      # The log is written by you (not root), so it stays readable on the volume.
      # shellcheck disable=SC2024
      sudo tailscaled "${tun[@]}" \
        --state="$state/tailscaled.state" --statedir="$state" \
        --socket=/var/run/tailscale/tailscaled.sock \
        >>"$state/tailscaled.log" 2>&1 &
      for _ in $(seq 1 30); do
        [ -S /var/run/tailscale/tailscaled.sock ] && break
        sleep 0.5
      done
    fi
    host="${TS_HOSTNAME:-$(hostname)}"
    # Reuse saved state; the auth key is only needed the first time (or if the
    # node was removed from the tailnet).
    if sudo tailscale up --ssh --hostname="$host" --timeout=20s >/dev/null 2>&1; then
      log "tailscale up as $host"
    elif [ -n "${TS_AUTHKEY:-}" ]; then
      if sudo tailscale up --ssh --hostname="$host" --authkey="$TS_AUTHKEY" --timeout=30s; then
        log "tailscale joined as $host"
      else
        log "tailscale up failed; see $state/tailscaled.log"
      fi
    else
      log "tailscale needs a login: set TS_AUTHKEY in .env, or run 'sudo tailscale up --ssh'"
    fi
  fi
fi

log "ready"
exec "$@"
