# Vaadin Directory Publish

A GitHub Action that releases a Vaadin add-on to [Vaadin Directory](https://vaadin.com/directory) when you push a version tag.
Your project keeps a standard Maven build: the action adds everything Directory-specific.

When a tag `vX.Y.Z` is pushed, the action:

1. reads the add-on name, title, vendor and Java version from `pom.xml`
2. builds version `X.Y.Z` with a plain `mvn clean package`
3. packages the jar, sources jar and javadoc jar into a Directory ZIP, adding the Vaadin add-on manifest entries
4. uploads the ZIP to Vaadin Directory, using the tag message as the release notes
5. creates a GitHub Release with the same notes and a link to the add-on in Directory

A tag with a suffix, such as `v1.2.0-rc1`, is uploaded as an unpublished Directory draft and marked as a GitHub pre-release.

## Usage

Get the Directory API key for your add-on and add it as the repository secret `DIRECTORY_API_KEY`:

```
gh secret set DIRECTORY_API_KEY
```

Add `.github/workflows/publish-directory.yml`:

```yaml
name: Publish to Vaadin Directory

on:
  push:
    tags: ['v[0-9]+.[0-9]+.[0-9]+*']

permissions:
  contents: write

jobs:
  publish:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0   # needed for the release notes

      - uses: samie/vaadin-directory-publish@v1
        with:
          api-key: ${{ secrets.DIRECTORY_API_KEY }}
```

Then release by tagging and pushing:

```
git tag -a v1.2.0 -m "Short summary" -m "Longer release notes"
git push origin v1.2.0
```

The annotated tag message is used as the release notes. A tag without a message uses the commit subjects since the previous tag instead.
The workflow never commits, so `pom.xml` can keep its `-SNAPSHOT` development version.

## Inputs

| Input | Default | Description |
|---|---|---|
| `api-key` | required | Vaadin Directory API key of the add-on |
| `github-release` | `true` | Create a GitHub Release. Needs `contents: write` permission. |
| `github-token` | `${{ github.token }}` | Token used for the GitHub Release |

## Outputs

| Output | Description |
|---|---|
| `version` | Released version, the tag without the `v` |
| `prerelease` | `true` when the version has a suffix |
| `directory-url` | Add-on page in Vaadin Directory |
| `zip` | Path of the uploaded ZIP |

## What is read from `pom.xml`

| Setting | Source |
|---|---|
| Directory add-on name | `<artifactId>`, which must match the name in the add-on's Directory URL |
| Title | `<name>`, falling back to `<artifactId>` |
| Vendor | `<organization><name>` |
| Java version | `maven.compiler.release`, `maven.compiler.target` or `java.version`, but at least 21. The build runs on that JDK and compiles for the pom's target. |

The Maven wrapper `./mvnw` is used if the project has one.

## Maven setup

The build must produce the add-on jar together with its sources and javadoc jars, which is the same setup that Maven Central requires:

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-source-plugin</artifactId>
    <executions>
        <execution>
            <id>attach-sources</id>
            <goals><goal>jar-no-fork</goal></goals>
        </execution>
    </executions>
</plugin>
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-javadoc-plugin</artifactId>
    <executions>
        <execution>
            <id>attach-javadocs</id>
            <goals><goal>jar</goal></goals>
        </execution>
    </executions>
</plugin>
```

The jars are expected as `target/<artifactId>-<version>.jar`, `-sources.jar` and `-javadoc.jar`, so don't change `finalName`.

## The Directory ZIP

```
META-INF/MANIFEST.MF            Directory manifest pointing to the add-on jar
<artifactId>-<version>.jar
<artifactId>-<version>-sources.jar
<artifactId>-<version>-javadoc.jar
LICENSE, README.md              when present in the project root
```

The add-on jar needs the manifest entries `Vaadin-Package-Version: 1` and `Implementation-Title/Version/Vendor`.
When the build doesn't set them, the action adds them to the copy of the jar that goes into the ZIP. The build output in `target/` is not modified.
A signed jar can't be changed. If it lacks these entries, the action fails and lists the entries for you to add in the build.

## Building the ZIP locally

To check the package without releasing, run the build and the packaging script from your project directory:

```
mvn versions:set -DnewVersion=1.2.0 -DgenerateBackupPoms=false
mvn clean package
VERSION=1.2.0 ARTIFACT_ID=my-addon TITLE="My Add-on" VENDOR="My Company" \
    path/to/vaadin-directory-publish/scripts/package.sh
```

The ZIP is created as `target/vaadin-directory/<artifactId>-<version>.zip`.
Revert the `pom.xml` version change afterwards.

## Troubleshooting

- **The build or the Directory upload fails:** nothing is published. Fix the problem, then move the tag: `git tag -d v1.2.0 && git push origin :refs/tags/v1.2.0`, and tag again.
- **Only the GitHub Release step fails:** don't re-run the workflow, because Directory would get a second upload. Create the release with `gh release create v1.2.0 --title 1.2.0 --verify-tag` instead.

## License

Apache License 2.0
