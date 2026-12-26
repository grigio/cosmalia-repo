#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
output=${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}

manifest=$("$script_dir/latest-manifest.sh")
changed=true

if [[ "${EVENT_NAME:-}" == "schedule" ]]; then
  url="https://grigio.github.io/cosmalia-repo/x86_64/manifest.txt?t=$(date +%s)"
  published=$(curl -fsSL --max-time 30 -H 'Cache-Control: no-cache' "$url" 2>/dev/null || true)
  if [[ -n "$published" && "$published" == "$manifest" ]]; then
    changed=false
  fi
fi

printf 'changed=%s\n' "$changed" >> "$output"
printf '%s\n' "$manifest"

if [[ "$changed" == true ]]; then
  echo "Update required." >&2
else
  echo "Published repository is already up to date." >&2
fi
