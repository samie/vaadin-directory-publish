#!/usr/bin/env bash
# Uploads ZIP to Vaadin Directory with the release notes file given as $1.
# Pre-release versions are uploaded as unpublished drafts.
# Environment: API_KEY, COMPONENT, ZIP, VERSION, PRERELEASE.
set -euo pipefail
notes_file="$1"

if [[ -z "$API_KEY" ]]; then
  echo "The api-key input is empty; set the DIRECTORY_API_KEY repository secret" >&2
  exit 1
fi
echo "::add-mask::$API_KEY"

publish=true
[[ "$PRERELEASE" == true ]] && publish=false
echo "Uploading $ZIP (version $VERSION, publish=$publish)"
response="$(mktemp)"
status="$(curl -sS -o "$response" -w '%{http_code}' -X POST \
    "https://vaadin.com/vaadincom/directory-service/upload/$COMPONENT?authKey=$API_KEY" \
    -H "accept: */*" \
    -F "file=@$ZIP;type=application/zip" \
    --form-string "publish=$publish" \
    -F "releaseNotes=<$notes_file")"
echo "HTTP $status"
cat "$response"; echo
[[ "$status" =~ ^2 ]]
