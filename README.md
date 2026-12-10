# agentic-devbox

[![CI](https://github.com/neopterygii/agentic-devbox/actions/workflows/ci.yml/badge.svg)](https://github.com/neopterygii/agentic-devbox/actions/workflows/ci.yml)

A container you live in: shell, editor, languages and AI coding agents, with
your work on a volume that survives every rebuild. It starts on a Raspberry Pi
400 and moves to a bigger server later without starting over.

This is a **template, not an image**. Nothing is published to a registry. You
make your own copy, build it on your own machine, and maintain it yourself.
That's the point: you end up understanding every line.

## Two ways in

1. **Guided:** paste [PROMPT.md](PROMPT.md) into Claude Code and let an agent
   build the devbox with you, explaining each step. Best if you want to learn
   how it works.
2. **Read the code:** use the reference implementation in
   [`template/`](template/) directly. It's under 400 lines in total, commented,
   and smoke-tested in CI on arm64 and amd64.

Either way, start with **Use this template** (top right on GitHub) so you get
your own repo.

## The idea in three layers

| Layer | What's in it | Lifetime |
|---|---|---|
| **Image** (`template/Dockerfile`) | System tools: git, tmux, neovim, ripgrep, fd, jq, fzf, Python + uv, Node LTS, gh, bubblewrap, optional Tailscale | Disposable: rebuilt whenever you like |
| **Home volume** | Your files and repos, Claude Code, logins, `~/.local/bin` tools, dotfiles | Permanent: the only thing that persists |
| **Secrets** | `.env` (git-ignored) and interactive logins | Never in the image or in git |

Why each rule exists, told through what broke without it:
[docs/lessons.md](docs/lessons.md).

## Quick start (Raspberry Pi 400)

Needs 64-bit Raspberry Pi OS, Docker, and ideally a USB 3 SSD. See
[docs/pi400.md](docs/pi400.md).

```sh
git clone https://github.com/<you>/<your-devbox-repo> devbox
cd devbox/template
cp .env.example .env        # set your timezone; Tailscale is optional
./devbox up                 # first build takes a while on a Pi
./devbox smoke              # check the box
./devbox shell              # you're in
```

Inside, the first time:

```sh
curl -fsSL https://claude.ai/install.sh | bash   # Claude Code, into ~/.local/bin
exec bash -l && claude                          # sign in with your own account
gh auth login
git config --global user.name  "Your Name"
git config --global user.email "you@example.com"
```

## The helper

| Command | Does |
|---|---|
| `./devbox up` / `down` | Start (building if needed) / stop and remove. The volume stays |
| `./devbox shell` | Open a shell inside |
| `./devbox smoke` | Run the smoke test |
| `./devbox drift` | List hand-installed tools a recreate would lose |
| `./devbox rebuild` | Fresh base image, rebuild, recreate, smoke test |
| `./devbox backup` / `restore F` | Archive the home volume to `backups/` / put one back |

## Getting in from elsewhere (optional)

Set `DEVBOX_TAILSCALE=true` and `TS_AUTHKEY` in `.env`, and the box joins your
tailnet with Tailscale SSH: `ssh dev@devbox` from any of your devices. Nothing
is published on the LAN. Your tailnet's access policy needs an SSH rule that
lets you in. The default policy allows your own devices.

## Ubuntu hosts

On Ubuntu 23.10 and later, AppArmor blocks the user namespaces that agent
sandboxes need. Install the small profile in `template/apparmor/` and enable
`compose.apparmor.yaml`. The details, and why `apparmor=unconfined` isn't
enough, are in [docs/lessons.md](docs/lessons.md#5-agent-sandboxes-need-user-namespaces-not-privileges).

## Docs

- [docs/lessons.md](docs/lessons.md): the design rules and the failures behind them
- [docs/pi400.md](docs/pi400.md): 64-bit OS, SSD, memory, build time
- [docs/maintenance.md](docs/maintenance.md): the monthly update routine, drift, Renovate
- [docs/moving-hosts.md](docs/moving-hosts.md): Pi → x86 server

## Tested on

| Host | Arch | Status |
|---|---|---|
| GitHub Actions `ubuntu-24.04` | amd64 | CI on every push (with the AppArmor profile) |
| GitHub Actions `ubuntu-24.04-arm` | arm64 | CI on every push (with the AppArmor profile) |
| Docker 29 on an x86 home server | amd64 | Built, smoke-tested, recreate and backup checked |
| Raspberry Pi 400, Raspberry Pi OS 64-bit | arm64 | Not yet: please report |

## A note for work use

Keep company code, data and credentials out of your devbox unless your
employer's policy allows them, and sign in only with accounts you're permitted
to use.

## License

MIT
