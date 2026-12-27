#!/usr/bin/env bash
# Check every power before it's signed: each must pass `crowid roost check`,
# and its download must be exactly what its sha256 says, with the files it
# takes out really in it. With BASE_REF set (a pull request's base branch),
# also show the lines of each power's summary that changed.
set -euo pipefail
cd "$(dirname "$0")/.."
crowid="${CROWID:-crowid}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The broken example must be refused, or the check itself is broken
if "$crowid" roost check tests/broken >/dev/null 2>&1; then
  echo "check.sh: crowid roost check passed tests/broken, which it must refuse" >&2
  exit 1
fi

# One field of a summary: `field sha256 file`
field() { sed -n "s/^$1: //p" "$2"; }

for dir in powers/*/; do
  name=$(basename "$dir")
  summary="$work/$name.summary"
  "$crowid" roost check "${dir%/}" > "$summary"
  download="$work/$name.download"
  curl -fsSL --proto =https --proto-redir =https -o "$download" "$(field download "$summary")"
  want=$(field sha256 "$summary")
  got=$(sha256sum "$download" | cut -d' ' -f1)
  if [ "$got" != "$want" ]; then
    echo "$name: its download's sha256 is $got, not $want" >&2
    exit 1
  fi
  extract=$(field extract "$summary")
  if [ "$extract" != none ]; then
    members=$(tar -tzf "$download")
    IFS=',' read -ra wanted <<< "$extract"
    for member in "${wanted[@]}"; do
      member="${member# }"
      if ! grep -Fxq -- "$member" <<< "$members"; then
        echo "$name: $member isn't in its download" >&2
        exit 1
      fi
    done
  fi
  echo "$name: ok"
done

[ -n "${BASE_REF:-}" ] || exit 0

# What changed, power by power, against the base branch
base="origin/$BASE_REF"
changes="$work/changes.md"
: > "$changes"
names=$( { git ls-tree --name-only "$base" powers/ | sed 's|^powers/||'; ls powers; } | sort -u)
for name in $names; do
  before="$work/$name.before"
  after="$work/$name.summary"
  : > "$before"
  [ -f "$after" ] || : > "$after"
  mkdir -p "$work/base/$name"
  if git show "$base:powers/$name/power.toml" > "$work/base/$name/power.toml" 2>/dev/null; then
    "$crowid" roost check "$work/base/$name" > "$before" 2>/dev/null || true
  fi
  if ! cmp -s "$before" "$after"; then
    {
      echo "### $name"
      echo '```diff'
      { diff "$before" "$after" || true; } | sed -n 's/^< /-/p; s/^> /+/p'
      echo '```'
    } >> "$changes"
  fi
done
[ -s "$changes" ] || echo "No power's summary changed." > "$changes"
cat "$changes"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  cat "$changes" >> "$GITHUB_STEP_SUMMARY"
fi
if [ -n "${PR_NUMBER:-}" ]; then
  gh pr comment "$PR_NUMBER" --body-file "$changes" ||
    echo "check.sh: couldn't comment on the pull request" >&2
fi
