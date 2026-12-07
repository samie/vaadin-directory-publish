"""Print the settings the action needs from a pom.xml as GitHub output lines.

Runs before Java is set up, so it parses the XML directly instead of using Maven.
Only simple ${property} references are resolved; parent poms are not read.
"""
import re
import sys
import xml.etree.ElementTree as ET

MIN_JAVA = 21


def main(path):
    root = ET.parse(path).getroot()
    ns = {"m": root.tag[1:].split("}")[0]} if root.tag.startswith("{") else {}
    p = "m:" if ns else ""

    def text(xpath):
        el = root.find("/".join(p + part for part in xpath.split("/")), ns)
        return el.text.strip() if el is not None and el.text else ""

    props = {}
    props_el = root.find(p + "properties", ns)
    if props_el is not None:
        for el in props_el:
            props[el.tag.split("}")[-1]] = (el.text or "").strip()
    for key in ("artifactId", "version", "name"):
        props["project." + key] = text(key)

    def resolve(value, depth=0):
        if depth > 10:
            return value
        resolved = re.sub(r"\$\{([^}]+)\}", lambda m: props.get(m.group(1), m.group(0)), value)
        return resolved if resolved == value else resolve(resolved, depth + 1)

    artifact_id = resolve(text("artifactId"))
    if not artifact_id:
        sys.exit(f"No artifactId in {path}")
    title = resolve(text("name")) or artifact_id
    vendor = resolve(text("organization/name"))

    java = MIN_JAVA
    for key in ("maven.compiler.release", "maven.compiler.target", "java.version"):
        value = resolve(props.get(key, ""))
        match = re.fullmatch(r"(?:1\.)?(\d+)", value)
        if match:
            java = max(java, int(match.group(1)))
            break

    for line in (
        f"artifact-id={artifact_id}",
        f"title={title}",
        f"vendor={vendor}",
        f"java-version={java}",
        f"directory-url=https://vaadin.com/directory/component/{artifact_id}",
    ):
        if "\n" in line:
            sys.exit(f"Unexpected newline in {line!r}")
        print(line)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "pom.xml")
