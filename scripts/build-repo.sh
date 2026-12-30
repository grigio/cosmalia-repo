#!/usr/bin/env bash
set -euo pipefail

expected_fpr="2CA9C0157338039326B8EBA5F346B6CF0A04CDCF"
expected_packages=(
  "cosmalia-session"
  "cosmalia-session-dinit"
  "cosmic-comp-traffic"
  "tinyasr-blood"
)

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd -- "$script_dir/.." && pwd)

if [[ $# -ne 3 ]]; then
  echo "usage: $0 INCOMING_DIR OUTPUT_DIR SIGNING_KEY_FILE" >&2
  exit 2
fi

incoming=$(realpath "$1")
out=$(realpath -m "$2")
keyfile=$(realpath "$3")

if [[ -z "$out" || "$out" == "/" ]]; then
  echo "error: refusing to use unsafe output directory: $out" >&2
  exit 1
fi
[[ -d "$incoming" ]] || { echo "error: incoming directory not found: $incoming" >&2; exit 1; }
[[ -f "$keyfile" ]] || { echo "error: signing key file not found: $keyfile" >&2; exit 1; }
[[ -f "$incoming/manifest.txt" ]] || { echo "error: $incoming/manifest.txt not found (run fetch-packages.sh first)" >&2; exit 1; }

gnupghome=$(mktemp -d)
cleanup() {
  gpgconf --homedir "$gnupghome" --kill all >/dev/null 2>&1 || true
  rm -rf "$gnupghome"
}
trap cleanup EXIT
chmod 700 "$gnupghome"
export GNUPGHOME="$gnupghome"

public_fpr=$(gpg --batch --with-colons --show-keys "$repo_root/cosmalia-repo.gpg" \
  | awk -F: '$1 == "fpr" { print $10; exit }')
if [[ "$public_fpr" != "$expected_fpr" ]]; then
  echo "error: public key fingerprint $public_fpr does not match expected $expected_fpr" >&2
  exit 1
fi

gpg --batch --quiet --import "$keyfile"
secret_fpr=$(gpg --batch --with-colons --list-secret-keys \
  | awk -F: '$1 == "fpr" { print $10; exit }')
if [[ "$secret_fpr" != "$expected_fpr" ]]; then
  echo "error: signing key fingerprint $secret_fpr does not match expected $expected_fpr" >&2
  exit 1
fi

declare -A manifest_digest=()
declare -A manifest_repo=()
manifest_lines=0
while IFS=$'\t' read -r repo _tag asset digest; do
  [[ -n "$repo" ]] || continue
  manifest_digest["$asset"]="$digest"
  manifest_repo["$asset"]="$repo"
  manifest_lines=$((manifest_lines + 1))
done < "$incoming/manifest.txt"
if (( manifest_lines != ${#expected_packages[@]} )); then
  echo "error: manifest.txt must contain exactly ${#expected_packages[@]} packages, found $manifest_lines" >&2
  exit 1
fi

mkdir -p "$out"
find "$out" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +
mkdir -p "$out/x86_64"

declare -A seen=()
shopt -s nullglob
for src in "$incoming"/*.pkg.tar.zst; do
  base=$(basename "$src")
  info=$(bsdtar -xOf "$src" .PKGINFO)
  pkgname=$(awk -F' = ' '$1 == "pkgname" { print $2; exit }' <<<"$info")
  pkgver=$(awk -F' = ' '$1 == "pkgver" { print $2; exit }' <<<"$info")
  pkgarch=$(awk -F' = ' '$1 == "arch" { print $2; exit }' <<<"$info")
  if [[ -z "$pkgname" || -z "$pkgver" || -z "$pkgarch" ]]; then
    echo "error: incomplete .PKGINFO in $base" >&2
    exit 1
  fi
  if [[ "$base" != "$pkgname-"* ]]; then
    echo "error: filename $base does not match package name $pkgname" >&2
    exit 1
  fi
  case " ${expected_packages[*]} " in
    *" $pkgname "*) ;;
    *)
      echo "error: unexpected package $pkgname in $base" >&2
      exit 1
      ;;
  esac
  if [[ -z "${manifest_digest[$base]:-}" ]]; then
    echo "error: $base is not listed in manifest.txt" >&2
    exit 1
  fi
  if [[ "${manifest_repo[$base]:-}" != "$pkgname" ]]; then
    echo "error: $base comes from unexpected source repository: ${manifest_repo[$base]:-}" >&2
    exit 1
  fi
  actual=$(sha256sum "$src")
  actual=${actual%% *}
  if [[ "sha256:$actual" != "${manifest_digest[$base]}" ]]; then
    echo "error: checksum mismatch for $base" >&2
    exit 1
  fi
  if [[ -n "${seen[$pkgname]:-}" ]]; then
    echo "error: duplicate package $pkgname ($base)" >&2
    exit 1
  fi
  seen["$pkgname"]=1

  dest="$out/x86_64/$base"
  cp -- "$src" "$dest"
  chmod 644 "$dest"
  gpg --batch --yes --pinentry-mode loopback --passphrase '' \
    --detach-sign --no-armor --local-user "$expected_fpr" \
    --output "$dest.sig" "$dest"
  echo "Signed $base ($pkgname $pkgver $pkgarch)"
done
shopt -u nullglob

for pkg in "${expected_packages[@]}"; do
  if [[ -z "${seen[$pkg]:-}" ]]; then
    echo "error: missing required package $pkg" >&2
    exit 1
  fi
done
if (( ${#seen[@]} != ${#expected_packages[@]} )); then
  echo "error: expected ${#expected_packages[@]} packages, got ${#seen[@]}" >&2
  exit 1
fi

cd "$out/x86_64"
pkgs=( *.pkg.tar.zst )
repo-add --sign --key "$expected_fpr" cosmalia.db.tar.gz "${pkgs[@]}"

# Replace repo-add's convenience symlinks with real files. GitHub Pages can
# dereference symlinks, but publishing regular files keeps the artifact simple.
for name in cosmalia.db cosmalia.db.sig cosmalia.files cosmalia.files.sig; do
  [[ -e "$name" ]] || { echo "error: repo-add did not create $name" >&2; exit 1; }
  target=$(readlink -f -- "$name")
  cp --remove-destination -- "$target" "$name"
done

gpg --batch --verify cosmalia.db.tar.gz.sig cosmalia.db.tar.gz
gpg --batch --verify cosmalia.files.tar.gz.sig cosmalia.files.tar.gz
for pkg in "${pkgs[@]}"; do
  gpg --batch --verify "$pkg.sig" "$pkg"
done

install -m 644 "$repo_root/cosmalia-repo.gpg" "$out/cosmalia-repo.gpg"
install -m 644 "$incoming/manifest.txt" "$out/x86_64/manifest.txt"
if [[ -f "$repo_root/index.html" ]]; then
  install -m 644 "$repo_root/index.html" "$out/index.html"
fi

index_template="$repo_root/templates/x86_64-index.html"
[[ -f "$index_template" ]] || { echo "error: missing $index_template" >&2; exit 1; }
awk -v manifest="$incoming/manifest.txt" '
  /<!-- PACKAGE_ROWS -->/ {
    while ((getline line < manifest) > 0) {
      n = split(line, f, "\t")
      if (n < 4) continue
      repo = f[1]
      tag = f[2]
      asset = f[3]
      digest = f[4]
      printf "        <tr>\n"
      printf "          <td><a href=\"%s\">%s</a><br><a class=\"small\" href=\"%s.sig\">detached signature</a></td>\n", asset, asset, asset
      printf "          <td><a href=\"https://github.com/grigio/%s/releases/tag/%s\">%s %s</a></td>\n", repo, tag, repo, tag
      printf "          <td><code class=\"digest\">%s</code></td>\n", digest
      printf "        </tr>\n"
    }
    close(manifest)
    next
  }
  { print }
' "$index_template" > "$out/x86_64/index.html"

echo "Repository built in $out:"
find "$out" -maxdepth 2 -type f -printf '  %P\n' | sort
