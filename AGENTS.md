# AGENTS.md

## What this project is

Public signed pacman repository for the Cosmalia packages, served from GitHub Pages:

- `cosmalia-session` for Arch Linux (systemd)
- `cosmalia-session-dinit` for Artix Linux (dinit)
- `cosmic-comp-traffic`, the shared compositor dependency
- `tinyasr-blood`, a Wayland speech-to-text overlay

The repository does not build packages. It downloads existing GitHub release assets from the corresponding `grigio` source repositories, verifies and signs them, builds a pacman database, and deploys the static output to GitHub Pages.

## Layout and flow

- `.github/workflows/update-repo.yml`: checks source releases on a schedule and on manual dispatch, then builds and deploys only when needed.
- `scripts/latest-manifest.sh`: resolves the latest matching `.pkg.tar.zst` asset from each source repository and prints the package manifest.
- `scripts/fetch-packages.sh`: downloads those assets into `incoming/` and verifies their SHA-256 digests.
- `scripts/check-updates.sh`: compares the latest manifest with the published `x86_64/manifest.txt` for scheduled runs.
- `scripts/build-repo.sh`: validates package metadata, signs packages, creates the signed pacman database with `repo-add --sign`, copies the public key and landing page, and generates `x86_64/index.html` from `templates/x86_64-index.html`.
- `cosmalia-repo.gpg`: public repository signing key.
- `index.html`: Pages landing page. `templates/x86_64-index.html`: template for the `x86_64/` directory index.

## Rules

- Never commit packages, generated repository files, `incoming/`, `public/`, or private keys. The CI signing key is provided through the GitHub Actions secret `SIGNING_KEY`; keep local backups outside this repository.
- Keep the fingerprint in `scripts/build-repo.sh` and the trust instructions in `README.md` and `index.html` in sync if the key is rotated.
- Keep install commands aligned between `README.md` and `index.html`; keep `templates/x86_64-index.html` focused on the human-readable file listing.
- Source release assets must match the naming in `scripts/latest-manifest.sh`; update the script if a source repository changes its asset names.
- Do not put current package versions, release tags, dates, or CI status in this file or other long-lived docs.
