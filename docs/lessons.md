# Lessons: why the template looks the way it does

Each rule below came from something that actually broke in a long-running
devbox. If you change one, you'll probably meet the failure next to it.

## 1. Only the home volume survives

**What broke:** tools installed with `apt` or copied into `/usr/local/bin` in a
running container were gone after the next image update. So were config
changes made under `/etc`.

**Why:** a container's filesystem is the image plus a thin writable layer. A
recreate throws that layer away. Only mounted volumes persist.

**Rule:** system tools go in the Dockerfile. Your own tools go in
`~/.local/bin`, which is on the volume. Run `./devbox drift` before any
recreate: it lists what would be lost.

## 2. PID 1 must reap zombies

**What broke:** after about three and a half days of uptime, every new
command started failing with exit code 1 and no output. Remote SSH logins
were refused too.

**Why:** PID 1 was `tail -f /dev/null`. When a process dies before its
children (an agent's command killed on timeout, for example), the orphans are
re-parented to PID 1, which is expected to `wait()` for them. `tail` never
does, so they stayed as zombies, each holding one slot of the container's pids
limit. Once the limit was full, nothing could fork.

**Rule:** `tini` is PID 1 (see `ENTRYPOINT`). If commands ever start failing
silently, check `cat /sys/fs/cgroup/pids.current /sys/fs/cgroup/pids.max`
before anything else.

## 3. Never bake SSH host keys into an image

**What broke:** every image rebuild changed the box's SSH host key, so every
client got a "REMOTE HOST IDENTIFICATION HAS CHANGED" warning.

**Why:** installing `openssh-server` runs `ssh-keygen -A` during the build,
so the keys end up in an image layer: new keys on every build, and the same
keys in every copy of the image. Tailscale SSH, running as root, adopts
`/etc/ssh` host keys if they exist.

**Rule:** this template doesn't install `openssh-server`. If you add it,
delete `/etc/ssh/ssh_host_*` in the same `RUN`, and generate keys at runtime
onto the home volume.

## 4. Put PATH before the interactive guard

**What broke:** an agent tool that started its shells as non-interactive login
shells couldn't find `claude` or anything else in `~/.local/bin`.

**Why:** most `.bashrc` files start with "if not interactive, return". Any
PATH change placed after that line never runs for scripts and tools.

**Rule:** the template's `.bashrc` sets `PATH` and the locale at the top,
before the guard. The Dockerfile also puts `~/.local/bin` on `PATH` for
`docker exec`.

## 5. Agent sandboxes need user namespaces, not privileges

**What broke:** Claude Code's and other agents' sandboxes (bubblewrap) failed
to start inside the container.

**Why:** bubblewrap creates an unprivileged user namespace. Docker's default
seccomp profile only allows `unshare`, namespaced `clone`, `mount` and their
relatives to containers with `CAP_SYS_ADMIN`.

**Rule:** `seccomp-userns.json` is Docker's own default profile plus exactly
those syscalls, and the container gets no extra capabilities. Don't "fix" it
with `--privileged` or `seccomp=unconfined`: that turns off the very layer the
agent's sandbox relies on. Regenerate the profile with
`make-seccomp-userns.py` after a major Docker upgrade.

**What still doesn't work:** sandboxes that mount a *fresh* `/proc` are
refused even with this profile, because Docker masks parts of `/proc` and the
kernel won't let a new procfs reveal them. Those sandboxes fail closed: they
refuse to run rather than running unsandboxed. The smoke test reports this as
`info`. Codex's sandbox works here; the Antigravity CLI's (agy) does not. Claude Code's
sandbox hasn't been checked yet. If you test it, try a sandboxed command in
Claude Code and report back.

**On Ubuntu 23.10+ hosts (including 24.04):** Ubuntu also restricts
unprivileged user namespaces with AppArmor. Check with
`sysctl kernel.apparmor_restrict_unprivileged_userns`: `1` means restricted.
There, the sandbox fails even with the seccomp profile
(`bwrap: Failed to make / slave: Permission denied`).

- `security_opt: apparmor=unconfined` does **not** fix it. The restriction
  targets unconfined processes, so the error only changes to
  `setting up uid map: Permission denied`.
- What works is Ubuntu's own pattern for browsers: a profile that is
  unconfined but explicitly allowed to create user namespaces.
  `template/apparmor/devbox-userns` is that profile, and
  `compose.apparmor.yaml` applies it to the devbox container only:

  ```sh
  sudo cp apparmor/devbox-userns /etc/apparmor.d/devbox-userns
  sudo apparmor_parser -r /etc/apparmor.d/devbox-userns
  # then in .env:  COMPOSE_FILE=compose.yaml:compose.apparmor.yaml
  ./devbox up && ./devbox smoke
  ```

- Avoid the host-wide alternative, `sysctl kernel.apparmor_restrict_unprivileged_userns=0`:
  it lifts the restriction for every process on the machine.

CI runs on Ubuntu 24.04 runners with this profile and fails if the sandbox
can't start. Raspberry Pi OS doesn't enable AppArmor by default, so the Pi
shouldn't need the profile. Its smoke test will tell you.

## 6. Keep Tailscale state on the volume

**What broke:** after rebuilds, the node registered again as `devbox-1`,
`devbox-2`, and so on, and SSH host keys changed.

**Rule:** `tailscaled` runs with `--statedir=~/.tailscale`, so the node
identity and the Tailscale-SSH host keys live on the volume. The auth key is
only used for the first join. Without `/dev/net/tun`, Tailscale falls back to
userspace networking: SSH into the box still works, but outbound traffic from
the box to other tailnet devices doesn't. Use `compose.tailscale.yaml` for
full networking.

## 7. No shell-outs in the tmux status bar

**What broke:** a status bar widget that ran a shell command every few
seconds leaked processes until the pids limit was full (see 2).

**Rule:** keep the status bar to tmux's own format strings (`#H`, `%H:%M`).

## 8. Set the locale explicitly

**What broke:** under Tailscale SSH, tmux and editors drew boxes and question
marks.

**Why:** Tailscale SSH skips PAM, so `/etc/default/locale` is never read.

**Rule:** the locale is set in the image's `ENV`, in `/etc/profile.d`, and at
the top of `.bashrc`. The redundancy is on purpose.

## 9. Secrets stay out of images and git

Anything in a `RUN`, `ARG` or `ENV` line can be read back with
`docker history`. Tokens go in `.env` (git-ignored) or in an interactive login
(`claude`, `gh auth login`), which saves them on the volume. Never paste a
token into an agent's chat.

## 10. Update your devbox on purpose

Auto-updaters such as Watchtower recreate the container when a new image
appears, which kills your tmux sessions and running agents mid-task. Rebuild
when you choose to: `./devbox rebuild` (see [maintenance](maintenance.md)).
