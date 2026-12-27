#!/usr/bin/env bash
# Fails if the TestNG 8 migration guide names a version that is not on Maven Central.
# The deployment runs it first, so the site never shows a command that cannot work yet.
# Usage: scripts/check-published-versions.sh
set -euo pipefail

cd "$(dirname "$0")/.."
docs=src/main/asciidoc
guide=$docs/migrating_to_testng_8.adoc
reference=$docs/migrating_to_testng_8_reference.adoc

# Prints the value of an AsciiDoc attribute: attribute <file> <name>
attribute() {
  local value
  value=$(sed -n "s/^:$2: *//p" "$1")
  if [[ -z $value ]]; then
    echo "No attribute $2 in $1" >&2
    return 1
  fi
  echo "$value"
}

missing=0
# check <version> <artifact>...
check() {
  local version=$1 artifact url
  shift
  if [[ $version == *-SNAPSHOT ]]; then
    echo "skipped   $* $version: a snapshot is not on Maven Central"
    return
  fi
  for artifact in "$@"; do
    url=https://repo1.maven.org/maven2/org/testng/$artifact/$version/$artifact-$version.pom
    status=$(curl --silent --head --location --retry 3 --retry-max-time 20 --max-time 30 \
      --output /dev/null --write-out '%{http_code}' "$url") || true
    case $status in
      200) echo "published org.testng:$artifact:$version" ;;
      404)
        echo "::error::org.testng:$artifact:$version is not on Maven Central"
        missing=1
        ;;
      # Such as 429, when Maven Central gets too many requests. That must not block the site.
      *) echo "::warning::No answer for org.testng:$artifact:$version (HTTP $status), not checked" ;;
    esac
  done
}

testng8=$(attribute "$guide" testng8-version)
testng8_reference=$(attribute "$reference" testng8-version)
asserts1=$(attribute "$guide" testng-asserts1-version)
asserts2=$(attribute "$guide" testng-asserts2-version)

if [[ $testng8 != "$testng8_reference" ]]; then
  echo "testng8-version is $testng8 in the guide and $testng8_reference in the reference page" >&2
  missing=1
fi

check "$testng8" testng testng-bom testng-cli testng-yaml testng-script testng-rewrite testng-otr
check "$asserts1" testng-asserts
check "$asserts2" testng-asserts
exit $missing
