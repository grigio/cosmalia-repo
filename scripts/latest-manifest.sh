#!/usr/bin/env bash
set -euo pipefail

# Query the latest GitHub release for each source repository and print the
# matching pacman package asset. Output is tab separated:
#   source-repo <TAB> release-tag <TAB> asset-name <TAB> sha256:<hex>

sources=(
  "cosmalia-session"
  "cosmalia-session-dinit"
  "cosmic-comp-traffic"
  "tinyasr-blood"
)

for repo in "${sources[@]}"; do
  release=$(gh api "repos/grigio/$repo/releases/latest")
  tag=$(jq -er '.tag_name' <<<"$release")
  match=$(jq -r --arg pkg "$repo" '
    .assets[]
    | select(.name | test("^" + $pkg + "-[0-9].*\\.pkg\\.tar\\.zst$"))
    | [.name, (.digest // ""), (.size | tostring)]
    | @tsv
  ' <<<"$release")

  if [[ -z "$match" || "$match" == *$'\n'* ]]; then
    echo "error: expected exactly one pacman package asset for $repo in grigio/$repo@$tag" >&2
    if [[ -n "$match" ]]; then
      echo "$match" >&2
    fi
    exit 1
  fi

  IFS=$'\t' read -r asset digest _ <<<"$match"
  if [[ ! "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    echo "error: release asset $asset has no usable sha256 digest ($digest)" >&2
    exit 1
  fi

  printf '%s\t%s\t%s\t%s\n' "$repo" "$tag" "$asset" "$digest"
done
