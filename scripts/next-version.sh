#!/usr/bin/env bash
#
# -------------------------------------------------------------
#  next-version.sh
# -------------------------------------------------------------
#  Description:
#    Determines the next semantic version of the Untold Engine
#    Skills kit by comparing the latest vX.Y.Z tag against the
#    commits that have landed on develop since.
#
#    Scans commit messages since the last tag for keywords that
#    indicate the bump level:
#      [API Change]       → major
#      [Feature]          → minor
#      [Patch]/[Bugfix]   → patch
#      (none found)       → patch (default)
#
#    Prints the next version number (e.g. 0.3.1), optionally
#    prefixed with "v" if the --with-v flag is used.
#
#  Optional Flags:
#    --with-v   : Print version with 'v' prefix (e.g. v0.3.1)
#    --cliff    : Run git-cliff to prepend a changelog section
#                 for the new version based on recent commits
#
#  Usage Examples:
#    ./scripts/next-version.sh
#    ./scripts/next-version.sh --with-v
#    ./scripts/next-version.sh --cliff
#
#  Notes:
#    - Must be executed from the repository root, on develop.
#    - This is a manual/local preview tool. The CI release
#      workflow (.github/workflows/version-and-tag.yml) computes
#      the bump independently and does not call this script.
#
# -------------------------------------------------------------

set -euo pipefail

WITH_V="false"
DO_CLIFF="false"

for arg in "$@"; do
  case "$arg" in
    --with-v) WITH_V="true" ;;
    --cliff)  DO_CLIFF="true" ;;
    *) echo "Unknown argument: $arg" >&2; exit 2 ;;
  esac
done

BASE_REF="$(git describe --tags --match 'v[0-9]*' --abbrev=0 2>/dev/null || echo v0.0.0)"

if [[ "${BASE_REF}" =~ ^v?([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  BASE_MAJOR="${BASH_REMATCH[1]}"
  BASE_MINOR="${BASH_REMATCH[2]}"
  BASE_PATCH="${BASH_REMATCH[3]}"
else
  echo "Could not parse base tag (got: ${BASE_REF})" >&2
  exit 1
fi

LOG="$(git log --pretty=%B "${BASE_REF}..HEAD" 2>/dev/null || git log --pretty=%B)"

if echo "$LOG" | grep -qi "\[API Change\]"; then
  LEVEL="major"
elif echo "$LOG" | grep -qi "\[Feature\]"; then
  LEVEL="minor"
elif echo "$LOG" | grep -qiE "\[Patch\]|\[Bugfix\]"; then
  LEVEL="patch"
else
  LEVEL="patch"
fi

case "$LEVEL" in
  major) NEXT="$((BASE_MAJOR+1)).0.0" ;;
  minor) NEXT="${BASE_MAJOR}.$((BASE_MINOR+1)).0" ;;
  patch) NEXT="${BASE_MAJOR}.${BASE_MINOR}.$((BASE_PATCH+1))" ;;
  *) echo "Unknown bump level: $LEVEL" >&2; exit 1 ;;
esac

if [[ "${WITH_V}" == "true" ]]; then
  echo "v${NEXT}"
else
  echo "${NEXT}"
fi

if [[ "${DO_CLIFF}" == "true" ]]; then
  command -v git-cliff >/dev/null 2>&1 || { echo "git-cliff not found. Install it first." >&2; exit 1; }
  TAG="v${NEXT}"
  RANGE="${BASE_REF}..HEAD"
  git cliff "${RANGE}" --tag "${TAG}" --prepend CHANGELOG.md
  echo "Prepended CHANGELOG.md with ${TAG} section."
fi
