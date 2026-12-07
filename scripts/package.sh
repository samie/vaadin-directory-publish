#!/usr/bin/env bash
# Packages the Maven build output in target/ into a Vaadin Directory ZIP:
#   META-INF/MANIFEST.MF   Directory manifest pointing to the add-on jar
#   <id>-<v>.jar           add-on jar, with Vaadin add-on manifest entries added if missing
#   <id>-<v>-sources.jar
#   <id>-<v>-javadoc.jar
#   LICENSE, README.md     if present in the project root
# The build output itself is not modified; the ZIP is made from copies.
# Environment: VERSION, ARTIFACT_ID, TITLE, VENDOR. Prints zip=<path>.
set -euo pipefail
export LC_ALL=C

out=target/vaadin-directory
stage="$out/stage"
base="$ARTIFACT_ID-$VERSION"
jar="target/$base.jar"

for file in "$jar" "target/$base-sources.jar" "target/$base-javadoc.jar"; do
  if [[ ! -f "$file" ]]; then
    echo "Missing $file. The build must produce the add-on jar with sources and javadoc jars;" >&2
    echo "see https://github.com/samie/vaadin-directory-publish#maven-setup" >&2
    exit 1
  fi
done

rm -rf "$out"
mkdir -p "$stage/META-INF"
cp "$jar" "target/$base-sources.jar" "target/$base-javadoc.jar" "$stage/"
for file in LICENSE README.md; do
  [[ -f "$file" ]] && cp "$file" "$stage/"
done

# Writes "Name: value" wrapped to 72 bytes per line, as the manifest format requires.
manifest_entry() {
  printf '%s: %s\n' "$1" "$2" | awk '{
    line = $0
    print substr(line, 1, 72)
    for (i = 73; i <= length(line); i += 71) print " " substr(line, i, 71)
  }'
}

# Adds Vaadin add-on entries to the staged jar manifest when the build did not set them.
staged_jar="$stage/$base.jar"
jar_manifest="$(unzip -p "$staged_jar" META-INF/MANIFEST.MF 2>/dev/null | tr -d '\r' || true)"
manifest_value() {
  printf '%s\n' "$jar_manifest" | awk -v key="$1" -F': ' '$1 == key { print substr($0, length(key) + 3); exit }'
}
existing_version="$(manifest_value Implementation-Version)"
if [[ -n "$existing_version" && "$existing_version" != "$VERSION" ]]; then
  echo "$jar has Implementation-Version $existing_version, expected $VERSION" >&2
  exit 1
fi
additions="$out/manifest-additions.mf"
: > "$additions"
add_if_missing() {
  [[ -n "$2" && -z "$(manifest_value "$1")" ]] && manifest_entry "$1" "$2" >> "$additions"
  return 0
}
add_if_missing Vaadin-Package-Version 1
add_if_missing Implementation-Title "$TITLE"
add_if_missing Implementation-Version "$VERSION"
add_if_missing Implementation-Vendor "$VENDOR"
if [[ -s "$additions" ]]; then
  if unzip -Z1 "$staged_jar" | grep -qE '^META-INF/[^/]+\.(SF|RSA|DSA|EC)$'; then
    echo "$jar is signed but lacks these manifest entries; add them in the build instead:" >&2
    cat "$additions" >&2
    exit 1
  fi
  echo "Adding to the jar manifest:" >&2
  cat "$additions" >&2
  jar --update --file "$staged_jar" --manifest "$additions"
fi

{
  manifest_entry Manifest-Version 1.0
  manifest_entry Vaadin-Package-Version 1
  manifest_entry Vaadin-Addon "$base.jar"
  [[ -n "$VENDOR" ]] && manifest_entry Implementation-Vendor "$VENDOR"
  manifest_entry Implementation-Title "$TITLE"
  manifest_entry Implementation-Version "$VERSION"
} > "$stage/META-INF/MANIFEST.MF"

zip_path="$out/$base.zip"
(cd "$stage" && zip -q -X -r "../$base.zip" META-INF $(ls | grep -vx META-INF))
unzip -l "$zip_path" >&2
echo "zip=$zip_path"
