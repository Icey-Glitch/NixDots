#!/usr/bin/env bash
# The wallpapers live in R2 inside an AES-256 password-protected zip, so the
# photos never sit in this public repo. Nix builds can't prompt for a password,
# so the build uses requireFile: run `fetch` once per machine to download,
# decrypt (you type the password) and add each photo to the Nix store.
#
#   wallpaper.sh fetch    download, decrypt (prompts), add to store
#
# wallpaper.json holds the zip URL and the name and hash of each photo in it.
# The build strips metadata from the generated images.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${WALLPAPER_IN_SHELL:-}" ]]; then
  WALLPAPER_IN_SHELL=1 exec nix shell nixpkgs#p7zip nixpkgs#curl nixpkgs#jq -c bash "$0" "$@"
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

case "${1:-}" in
  fetch)
    json="$here/wallpaper.json"
    curl -fL --progress-bar -o "$work/wallpapers.zip" "$(jq -r .url "$json")"
    mapfile -t names < <(jq -r '.files[].name' "$json")
    mapfile -t hashes < <(jq -r '.files[].hash' "$json")

    # 7z prompts for the password itself (not echoed, not visible in ps)
    7z e -o"$work/out" "$work/wallpapers.zip" "${names[@]}"

    # requireFile in pkgs/default.nix looks for each file under its own name
    for i in "${!names[@]}"; do
      got="$(nix hash file --sri "$work/out/${names[$i]}")"
      if [[ "$got" != "${hashes[$i]}" ]]; then
        echo "${names[$i]}: hash $got does not match ${hashes[$i]} in wallpaper.json" >&2
        exit 1
      fi
      nix-store --add-fixed sha256 "$work/out/${names[$i]}"
    done
    ;;
  *)
    sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
    exit 2
    ;;
esac
