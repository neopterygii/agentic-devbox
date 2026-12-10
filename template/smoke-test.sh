#!/usr/bin/env bash
# Checks a running devbox from the inside. Exit code = number of failures.
# Run it with:  ./devbox smoke    (or: docker compose exec devbox smoke-test.sh)
set -uo pipefail

fail=0
ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; fail=$((fail + 1)); }
warn() { printf '  warn  %s\n' "$*"; }
expect() { # expect <ok message> <failure message> <command...>
  local good="$1" failed="$2"; shift 2
  if "$@" >/dev/null 2>&1; then ok "$good"; else bad "$failed"; fi
}
check() { # check <label> <command...>
  local label="$1"; shift
  local out
  if out="$("$@" 2>&1)"; then ok "$label: $(head -n1 <<<"$out")"; else bad "$label"; fi
}

echo "== identity and process model"
on_path=no
case ":$PATH:" in *":$HOME/.local/bin:"*) on_path=yes ;; esac
expect "running as $(id -un) (uid 1000)" "uid is $(id -u), expected 1000" test "$(id -u)" = 1000
expect "tini is PID 1" "PID 1 is $(cat /proc/1/comm), expected tini" test "$(cat /proc/1/comm)" = tini
expect "$HOME is a mounted volume" "$HOME is not a volume: work there is lost on recreate" mountpoint -q "$HOME"
expect "$HOME is writable" "$HOME is not writable" test -w "$HOME"
expect "passwordless sudo" "sudo needs a password" sudo -n true
expect "\$HOME/.local/bin is on PATH" "\$HOME/.local/bin is not on PATH" test "$on_path" = yes
expect "locale en_US.UTF-8" "locale is not en_US.UTF-8" sh -c 'locale | grep -q LANG=en_US.UTF-8'

echo "== tools"
check git     git --version
check tmux    tmux -V
check nvim    nvim --version
check rg      rg --version
check fd      fd --version
check jq      jq --version
check fzf     fzf --version
check python3 python3 --version
check uv      uv --version
check node    node --version
check npm     npm --version
check gh      gh --version
check bwrap   bwrap --version
check socat   socat -V
if command -v tailscale >/dev/null; then check tailscale tailscale version; fi

echo "== agent sandbox"
# bubblewrap needs an unprivileged user namespace. Docker's default seccomp
# profile blocks that; compose.yaml loads seccomp-userns.json to allow it.
if bwrap --unshare-all --share-net --ro-bind / / --dev /dev --bind /proc /proc true 2>/tmp/bwrap.err; then
  ok "bubblewrap can create a sandbox (user, pid, mount namespaces)"
else
  # SMOKE_STRICT=1 (used in CI) makes this a failure instead of a warning.
  if [ "${SMOKE_STRICT:-0}" = 1 ]; then sandbox_msg=bad; else sandbox_msg=warn; fi
  "$sandbox_msg" "bubblewrap can't create a sandbox: $(head -n1 /tmp/bwrap.err)"
  warn "  check that compose.yaml loads seccomp-userns.json; on Ubuntu hosts add compose.apparmor.yaml (docs/lessons.md)"
fi
# A sandbox that mounts a FRESH /proc is refused inside Docker (its masked /proc
# paths block it). Sandboxes that need one fail closed; see docs/lessons.md.
if bwrap --unshare-user --unshare-pid --ro-bind / / --dev /dev --proc /proc true 2>/dev/null; then
  ok "fresh /proc mounts allowed"
else
  echo "  info  fresh /proc mounts refused (normal in Docker; affects some agent sandboxes)"
fi

echo "== agents (installed by you, on the volume)"
if command -v claude >/dev/null; then
  check claude claude --version
else
  warn "Claude Code not installed yet: curl -fsSL https://claude.ai/install.sh | bash"
fi

echo
if [ "$fail" -eq 0 ]; then echo "smoke test passed"; else echo "smoke test: $fail failure(s)"; fi
exit "$fail"
