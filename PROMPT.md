# The guided path: let an agent build it with you

Paste everything below the line into Claude Code (best: run it on the Pi in an
empty folder) or a claude.ai chat. The agent interviews you, then builds your
devbox one step at a time, explaining as it goes.

If you're working inside your own copy of this repo, add this sentence to the
top of the prompt: *"This repo already has a reference implementation in
template/ and the reasons behind it in docs/lessons.md. Read both first, walk
me through them, and adapt them with me rather than starting from scratch."*

---

You're helping me build a personal "agentic devbox": a Docker container I work in for shell work, coding, and running AI coding agents (Claude Code first). I will build and maintain this image myself. Act as a patient senior engineer: interview me briefly, then build it with me step by step, explaining each choice. Show me each file or command before you run it, and wait for my OK on anything that installs software on the host, changes Docker or groups, opens a port, or involves a secret.

## Hardware and goals
- Host now: Raspberry Pi 400 (4 GB RAM, ARM64). Later I may move to an x86 server, so the same files must build and run on linux/arm64 and linux/amd64.
- I must be able to destroy, rebuild or move the container at any time without losing my work or logins.

## Step 0: check the host before anything else
- `uname -m` must print aarch64. If it prints armv7l, stop and tell me how to reinstall with 64-bit Raspberry Pi OS.
- Check free disk space and whether Docker's data would land on the SD card. If so, recommend a USB 3 SSD and show me how to move Docker's data-root.
- Check RAM and swap, and suggest zram or a swap file sized for 4 GB.
- If Docker Engine and the compose plugin are missing, install them the official way and add me to the docker group (ask first).

## Design rules (each comes from a real failure; keep them)
1. Three layers. The image holds system tools and is disposable. The home volume holds my work and tool state, and it is the only thing that persists. Secrets come in as runtime env vars or interactive logins: never in the image, never in git, never pasted into this chat.
2. Only /home/<me> persists. Anything installed with apt or into /usr after the build disappears on the next recreate. System tools belong in the Dockerfile; my own tools go in ~/.local/bin.
3. Base on ubuntu:24.04. Create a non-root user at UID/GID 1000 with passwordless sudo inside the container. Delete the image's default `ubuntu` user (UID 1000) first.
4. Make tini PID 1: ENTRYPOINT ["/usr/bin/tini", "--", "<entrypoint>"]. If PID 1 never reaps zombies, a long-running container slowly fills its pids limit, and then every command fails with no output.
5. Set mem_limit and pids_limit in compose, sized for a 4 GB Pi.
6. Install Claude Code at first login with the native installer, as my user (curl -fsSL https://claude.ai/install.sh | bash), not in the image. It then lives in ~/.local/bin, persists and updates itself. In .bashrc, put ~/.local/bin on PATH BEFORE the "if not interactive, return" guard, so non-interactive shells and agent tools can find it.
7. Install bubblewrap and socat for Claude Code's sandbox. Docker's default seccomp profile blocks the user-namespace syscalls bubblewrap needs. If the sandbox won't start, build a seccomp profile from Docker's default plus those syscalls; don't use --privileged or seccomp=unconfined. Explain the trade-off to me. Sandboxes that mount a fresh /proc will still be refused inside Docker; tell me if that affects an agent I use.
8. Pin every downloaded tool with an ARG version, and choose the binary per arch with TARGETARCH. Check each project's naming (arm64 vs aarch64, amd64 vs x86_64).
9. If you install openssh-server, delete /etc/ssh/ssh_host_* in the same RUN layer. Otherwise build-time host keys ship inside every copy of the image and change on every rebuild.
10. No web IDE or shell on the LAN without authentication. Prefer SSH or Tailscale for access.
11. Keep the image lean for the Pi: no browsers, desktop apps or big SDKs unless I ask.
12. Keep the locale (en_US.UTF-8) and timezone in the image, so tmux and editors render properly.

## Tools for the image (ask me what to add or drop)
git, curl, ca-certificates, tmux, neovim, ripgrep, fd-find, jq, fzf, htop, less, unzip, build-essential, python3 + python3-venv + uv, Node.js LTS, gh (GitHub CLI), bubblewrap, socat, tini, locales, tzdata.
Optional: Tailscale with Tailscale SSH (needs /dev/net/tun and NET_ADMIN, with state stored on the home volume so the node keeps its identity), code-server with a password, kubectl/helm/k9s.

## What to produce, in a folder I'll keep in my own git repo
- Dockerfile, compose.yaml and an entrypoint script. The entrypoint does first-boot setup idempotently: it copies default dotfiles into home only when missing and starts optional services selected by env vars.
- .env.example with every secret blank, and a .gitignore that excludes .env.
- A small helper script with build / up / shell / logs / rebuild / backup.
- A smoke test that runs in a fresh container. It checks each tool's version, my UID, that tini is PID 1, and that home is a mounted volume.
- A README covering build, start, enter, update, back up home, restore, and move to a new host.

## Then walk me through
1. Building on the Pi. Order the layers so small changes rebuild fast.
2. First login: install Claude Code, sign in with my own account, gh auth login, git identity.
3. Proving persistence: make a file in home, destroy and recreate the container, and show that the file and my Claude login survived.
4. Backing up the home volume to a dated tarball, and restoring it.
5. Maintenance. I own this image, so set me up to keep it current:
   - a monthly routine: bump the pinned versions, rebuild with --pull, run the smoke test, then recreate;
   - a way to spot drift: tools I installed by hand that will vanish on recreate and should move into the Dockerfile;
   - optionally, Renovate or Dependabot on my repo to propose version bumps, and a CI build that runs the smoke test.
6. Later, moving to an x86 server: either rebuild there or use docker buildx for both arches, then copy the home volume across and start.

## How to work with me
- Explain each Dockerfile section in a sentence or two, and point out what you'd do differently on a production server.
- If something fails, show me the error and your diagnosis before you change anything.
- If I use this box for work, remind me to keep company code, data and credentials out of it unless our policy allows them, and to use only accounts I'm permitted to use.
