#!/usr/bin/env bash
# Writes release notes for TAG to the file given as $1: the annotated tag message,
# or the commit subjects since the previous tag when the tag has no message.
set -euo pipefail
notes_file="$1"

if [[ "$(git rev-parse --is-shallow-repository)" == true ]]; then
  echo "Release notes need the full git history; use actions/checkout with fetch-depth: 0" >&2
  exit 1
fi

# checkout may leave the annotated tag peeled to a commit, so fetch it again
git fetch --force origin "+refs/tags/$TAG:refs/tags/$TAG"
notes=""
if [[ "$(git cat-file -t "$TAG")" == tag ]]; then
  notes="$(git for-each-ref --format='%(contents:subject)%0a%0a%(contents:body)' "refs/tags/$TAG")"
fi
if [[ -z "${notes//[[:space:]]/}" ]]; then
  if previous="$(git describe --tags --abbrev=0 "$TAG^" 2>/dev/null)"; then
    notes="$(git log --format='- %s' "$previous..$TAG")"
  else
    notes="$(git log --format='- %s' "$TAG")"
  fi
fi
printf '%s\n' "$notes" > "$notes_file"
cat "$notes_file"
