# Moving to a new host (for example, Pi to an x86 server)

The image is rebuilt on the new host. Only the home volume moves.

## On the old host

```sh
./devbox drift      # anything listed as "lost on recreate"? Add it to the Dockerfile first
./devbox backup     # writes backups/home-<date>.tar.gz
git push            # your Dockerfile and compose changes
```

Copy the backup file to the new host, for example with
`scp backups/home-*.tar.gz newhost:`.

## On the new host

```sh
git clone <your repo> devbox && cd devbox/template
cp .env.example .env            # or copy your old .env across: it holds secrets, so copy it privately
mkdir -p backups && mv ~/home-*.tar.gz backups/
./devbox up                     # builds natively for this host's architecture
./devbox restore backups/home-<date>.tar.gz
./devbox smoke
```

Raise `DEVBOX_MEM_LIMIT` in `.env` to suit the bigger machine. If the new host
runs Ubuntu 23.10 or later, install the AppArmor profile and overlay as well
(see the "Ubuntu hosts" section of the README). Otherwise the smoke test will
warn that the sandbox can't start.

## Things that come along, and things that don't

| Comes along (on the volume) | Rebuilt or redone |
|---|---|
| Your files and repos | The image (rebuilt natively) |
| Claude Code and its login | Docker on the host |
| `gh` login and git config | Host firewall and SSH settings |
| Tailscale node identity | Old host's node: remove it in the Tailscale admin console if the old box stays online |

If both hosts run at the same time with the same Tailscale state, they'll
fight over one node identity. Stop the old devbox before starting the new one.

## Tools in ~/.local/bin and architecture

Binaries in `~/.local/bin` are built for one CPU architecture. Claude Code
re-downloads the right build when you run its installer again:
`curl -fsSL https://claude.ai/install.sh | bash`. Reinstall any other binaries
you put there yourself.
