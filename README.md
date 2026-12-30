# Cosmalia package repository

Signed pacman repository for Arch Linux (systemd) and Artix Linux (dinit).

Repository URL:

```text
https://grigio.github.io/cosmalia-repo/x86_64
```

It contains the latest GitHub release package from each source repository:

| Package | Source | Target |
| --- | --- | --- |
| `cosmalia-session` | [grigio/cosmalia-session](https://github.com/grigio/cosmalia-session) | Arch Linux, systemd |
| `cosmalia-session-dinit` | [grigio/cosmalia-session-dinit](https://github.com/grigio/cosmalia-session-dinit) | Artix Linux, dinit |
| `cosmic-comp-traffic` | [grigio/cosmic-comp-traffic](https://github.com/grigio/cosmic-comp-traffic) | Dependency for both session packages |
| `tinyasr-blood` | [grigio/tinyasr-blood](https://github.com/grigio/tinyasr-blood) | Wayland speech-to-text overlay |

The packages are built by their source repositories. This repository signs and indexes the latest release assets.

## Install

Import and locally trust the repository signing key once:

```sh
curl -fsSLO https://grigio.github.io/cosmalia-repo/cosmalia-repo.gpg
sudo pacman-key --add cosmalia-repo.gpg
sudo pacman-key --lsign-key 2CA9C0157338039326B8EBA5F346B6CF0A04CDCF
```

Add the repository to `/etc/pacman.conf`:

```ini
[cosmalia]
SigLevel = Required
Server = https://grigio.github.io/cosmalia-repo/x86_64
```

Then install the session package:

```sh
sudo pacman -Syu
```

Arch Linux (systemd):

```sh
sudo pacman -S cosmic-comp-traffic cosmalia-session
```

Artix Linux (dinit):

```sh
sudo pacman -S cosmic-comp-traffic cosmalia-session-dinit
```

Standalone package:

```sh
sudo pacman -S tinyasr-blood
```

Installing `cosmic-comp-traffic` explicitly on both Arch and Artix makes sure pacman selects the replacement for the stock `cosmic-comp` package. `cosmalia-session` also depends on `cosmic-comp-traffic` directly, so `sudo pacman -S cosmalia-session` alone will pull it in. The other dependencies come from the distribution repositories.

## Automatic updates

The workflow in `.github/workflows/update-repo.yml`:

1. Runs every 15 minutes, on pushes to `main`, and on manual dispatch.
2. Queries the latest release of the four source repositories and compares it with the published `x86_64/manifest.txt`.
3. On a change, downloads each release `.pkg.tar.zst`, verifies the sha256 digest reported by GitHub, and checks the package metadata.
4. Signs each package as a detached `.sig`, rebuilds the pacman database with `repo-add --sign`, and deploys the result to GitHub Pages.

A manual run with `workflow_dispatch` forces a rebuild even if the versions have not changed. Scheduled runs are skipped when the published manifest already matches the latest releases.

## Signing key

- Public key: [`cosmalia-repo.gpg`](cosmalia-repo.gpg)
- Fingerprint: `2CA9C0157338039326B8EBA5F346B6CF0A04CDCF`
- Private key: stored in the GitHub Actions secret `SIGNING_KEY`; it is not in this repository.

Every package has a detached `.pkg.tar.zst.sig` file and the pacman database has a `.db.sig` file. If the signing key is rotated, update `cosmalia-repo.gpg`, the fingerprint in `scripts/build-repo.sh`, this README and `index.html`, and the `SIGNING_KEY` secret.
