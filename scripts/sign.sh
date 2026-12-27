#!/usr/bin/env bash
# Sign and publish Roost's index: every power in powers/, and every entry
# in revoked.toml. Run it from a clean checkout of main. It asks for the
# key's passphrase.
#
# Run it again at least every 14 days: an index lasts 14 days, and after
# that machines stop installing and updating from it.
#
#   scripts/sign.sh            sign, check and publish
#   scripts/sign.sh --dry-run  sign and check into out/, publish nothing
set -euo pipefail
cd "$(dirname "$0")/.."
key="${ROOST_KEY:-$HOME/.minisign/roost.key}"
crowid="${CROWID:-crowid}"
case "${1:-}" in
  "") dry=false ;;
  --dry-run) dry=true ;;
  *) echo "usage: scripts/sign.sh [--dry-run]" >&2; exit 2 ;;
esac

if ! $dry && { [ -n "$(git status --porcelain)" ] || [ "$(git branch --show-current)" != main ]; }; then
  echo "sign.sh: sign from a clean checkout of main" >&2
  exit 1
fi

# Every power must pass crowid's own check
for dir in powers/*/; do
  "$crowid" roost check "${dir%/}" > /dev/null
done

# The version only goes up: one more than the live index's
last=0
if ! $dry; then
  if view=$(gh release view index 2>&1); then
    last=$(gh release download index -p index.toml -O - |
      python3 -c 'import sys, tomllib; print(tomllib.load(sys.stdin.buffer)["version"])')
  elif [[ "$view" != *"release not found"* ]]; then
    echo "sign.sh: can't read the live index: $view" >&2
    exit 1
  fi
fi
version=$((last + 1))
now=$(date -u +%s)
published=$(date -u -d "@$now" +%Y-%m-%dT%H:%M:%SZ)
expires=$(date -u -d "@$((now + 14 * 86400))" +%Y-%m-%dT%H:%M:%SZ)

# Each power.toml goes in whole, as a [[power]]; its tables become power's
mkdir -p out
index=out/index.toml
{
  echo "# Roost's index, from scripts/sign.sh. Machines check its signature"
  echo "# before they read a word of it."
  echo "version = $version"
  echo "published = $published"
  echo "expires = $expires"
  for file in powers/*/power.toml; do
    echo
    echo "[[power]]"
    sed -E 's/^\[\[([a-z_.]+)\]\]$/[[power.\1]]/; s/^\[([a-z_.]+)\]$/[power.\1]/' "$file"
  done
  echo
  cat revoked.toml
} > "$index"

# It must read back as exactly these powers
python3 - "$index" powers/*/power.toml <<'PY'
import sys, tomllib
index = tomllib.load(open(sys.argv[1], "rb"))
names = sorted(p["name"] for p in index.get("power", []))
wanted = sorted(tomllib.load(open(f, "rb"))["name"] for f in sys.argv[2:])
if names != wanted:
    sys.exit(f"sign.sh: the index has {names}, not {wanted}")
PY

rm -f "$index.minisig"
minisign -S -s "$key" -m "$index" -x "$index.minisig"
minisign -V -p roost.pub -m "$index" -x "$index.minisig"

if $dry; then
  echo "Signed version $version into out/. A dry run: nothing was published."
  exit 0
fi
if ! gh release view index >/dev/null 2>&1; then
  gh release create index --title "Roost's index" \
    --notes "Roost's signed index: machines fetch index.toml and index.toml.minisig from here."
fi
gh release upload index "$index" "$index.minisig" --clobber
echo "Published Roost's index, version $version. It expires $expires."
