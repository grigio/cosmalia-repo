#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
out_dir=${1:?usage: fetch-packages.sh OUTPUT_DIR}

mkdir -p "$out_dir"
find "$out_dir" -maxdepth 1 -type f \
  \( -name '*.pkg.tar.zst' -o -name '*.pkg.tar.zst.sig' -o -name 'manifest.txt' \) \
  -delete

manifest=$("$script_dir/latest-manifest.sh")
printf '%s\n' "$manifest" > "$out_dir/manifest.txt"

while IFS=$'\t' read -r repo tag asset digest; do
  echo "Fetching grigio/$repo@$tag: $asset"
  gh release download "$tag" \
    --repo "grigio/$repo" \
    --pattern "$asset" \
    --dir "$out_dir" \
    --clobber

  actual=$(sha256sum "$out_dir/$asset")
  actual=${actual%% *}
  expected=${digest#sha256:}
  if [[ "$actual" != "$expected" ]]; then
    echo "error: checksum mismatch for $asset" >&2
    exit 1
  fi
done <<<"$manifest"
