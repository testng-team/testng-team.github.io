#!/usr/bin/env bash
# Fails if the TestNG 8 migration guide names a version that is not on Maven Central.
# Each pull request runs it with --strict, and the deployment runs it again as a second guard.
# Usage: scripts/check-published-versions.sh [--strict]
#   --strict  also fails when Maven Central gives no answer, such as a 429 for too many requests.
#             Without it, the script only warns, so that Maven Central cannot block the site.
set -euo pipefail

strict=0
case ${1:-} in
  '') ;;
  --strict) strict=1 ;;
  *) echo "Unknown option: $1" >&2; exit 2 ;;
esac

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
      *)
        if ((strict)); then
          echo "::error::No answer for org.testng:$artifact:$version (HTTP $status), run the check again"
          missing=1
        else
          echo "::warning::No answer for org.testng:$artifact:$version (HTTP $status), not checked"
        fi
        ;;
    esac
  done
}

testng8=$(attribute "$guide" testng8-version)
testng8_reference=$(attribute "$reference" testng8-version)
cli_jcommander=$(attribute "$guide" testng-cli-jcommander-version)
asserts1=$(attribute "$guide" testng-asserts1-version)
asserts2=$(attribute "$guide" testng-asserts2-version)

if [[ $testng8 != "$testng8_reference" ]]; then
  echo "testng8-version is $testng8 in the guide and $testng8_reference in the reference page" >&2
  missing=1
fi

check "$testng8" testng testng-bom testng-cli testng-yaml testng-script testng-rewrite testng-otr
check "$cli_jcommander" testng-cli-jcommander
check "$asserts1" testng-asserts
check "$asserts2" testng-asserts
exit $missing
