#!/usr/bin/env bash
# Turns the pushed tag vX.Y.Z[-suffix] into the version and pre-release flag.
set -euo pipefail

if [[ "$REF_TYPE" != tag ]]; then
  echo "This action runs on tag pushes (vX.Y.Z), not on a $REF_TYPE" >&2
  exit 1
fi
# Only the git tag has the "v" prefix; Directory and Maven get the bare version
version="${TAG#v}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]]; then
  echo "Tag $TAG does not give a valid version: $version" >&2
  exit 1
fi
prerelease=false
[[ "$version" == *-* ]] && prerelease=true
echo "version=$version" | tee -a "$GITHUB_OUTPUT"
echo "prerelease=$prerelease" | tee -a "$GITHUB_OUTPUT"
