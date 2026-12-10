#!/usr/bin/env python3
"""Build seccomp-userns.json: Docker's default seccomp profile plus the syscalls
an unprivileged user-namespace sandbox (bubblewrap, used by Claude Code and other
agent CLIs) needs.

The container gains no capabilities. Docker's default profile only allows these
calls with CAP_SYS_ADMIN; here they're allowed without it, and the kernel still
only lets them act inside a user namespace the process created itself.

Regenerate after a major Docker upgrade, so the base stays current:

  v=$(docker version --format '{{.Server.Version}}')
  curl -fsSL "https://raw.githubusercontent.com/moby/moby/docker-v$v/vendor/github.com/moby/profiles/seccomp/default.json" -o /tmp/default.json
  python3 make-seccomp-userns.py /tmp/default.json > seccomp-userns.json
"""
import json
import sys

USERNS_SYSCALLS = [
    "clone", "unshare", "setns",
    "mount", "umount", "umount2", "mount_setattr", "move_mount", "open_tree",
    "fsopen", "fsconfig", "fsmount", "fspick",
    "pivot_root", "chroot", "sethostname", "setdomainname",
]

with open(sys.argv[1]) as f:
    profile = json.load(f)

profile["syscalls"].append({
    "names": USERNS_SYSCALLS,
    "action": "SCMP_ACT_ALLOW",
    "comment": "agentic-devbox: unprivileged user-namespace sandboxes (bubblewrap); no added capabilities",
})
json.dump(profile, sys.stdout, indent=1)
sys.stdout.write("\n")
