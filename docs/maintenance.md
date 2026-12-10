# Keeping your devbox current

You own this image, so you keep it updated. It takes about 15 minutes a month.

## Monthly routine

1. **Look for drift:** `./devbox drift`. Anything listed as "lost on
   recreate" goes into the Dockerfile now, or it's gone after step 4.
2. **Back up:** `./devbox backup`.
3. **Bump the pins** at the top of the Dockerfile (`NVIM_VERSION`,
   `GH_VERSION`, `TAILSCALE_VERSION`, the `uv` tag, and `NODE_MAJOR` when a
   new Node LTS arrives). Each project's GitHub releases page shows its latest
   version. Renovate (below) can do this for you.
4. **Rebuild:** `./devbox rebuild`. It pulls a fresh Ubuntu base (security
   updates), rebuilds, recreates the container and runs the smoke test.
5. **Commit** the Dockerfile changes with a message saying what you bumped.

Claude Code updates itself because it lives in `~/.local/bin`, so it isn't
part of this routine.

## If a rebuild breaks something

Your home volume is untouched by rebuilds, so only the image is at stake.
Revert the Dockerfile change (`git revert` or `git checkout HEAD~1 -- Dockerfile`),
then run `./devbox rebuild` again.

## Automating the bumps with Renovate (optional)

The `# renovate:` comments above each pinned `ARG` let
[Renovate](https://docs.renovatebot.com/) open a pull request whenever a new
version comes out. To use it on your copy of this repo:

1. Install the [Renovate GitHub app](https://github.com/apps/renovate) on the repo.
2. Keep `renovate.json` (already in this repo). It reads those comments and
   also updates the `FROM` lines and the GitHub Actions versions.
3. The CI workflow builds and smoke-tests every pull request, so a green check
   means the bump builds on both architectures.

## Restoring a backup

```sh
./devbox restore backups/home-20270115-093000.tar.gz
```

It asks for confirmation, then replaces the whole home volume with the
backup's contents.
