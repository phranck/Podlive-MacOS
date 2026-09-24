#!/usr/bin/env bash
#
#  check-notices.sh
#  Holds THIRD-PARTY-NOTICES.md against what PlayableAirplay says it carries.
#
#  The notices file names the packages that arrive through PlayableAirplay, and
#  the package is where a change to them happens. Nothing about such a change
#  reaches this repository on its own: the app goes on crediting what the package
#  dropped, and credits nothing for what it took on, and no build fails over it.
#  That happened once already, and it took reading the package to notice.
#
#  So this keeps a copy of that package's NOTICE and compares the two. A
#  difference is the signal to read the notice and bring the notices file in
#  line; once that is done, --update takes the new notice as the reference.
#
#  Nothing is derived from the notice automatically, because it is prose written
#  for a person and a parser would answer changes in wording as though they were
#  changes in what ships.
#
#      Scripts/check-notices.sh
#      Scripts/check-notices.sh --update
#
#  Copyright © 2026 LAYERED. All rights reserved.
#

set -euo pipefail

readonly REPOSITORY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_FILE="${REPOSITORY_ROOT}/App/Podlive.xcodeproj/project.pbxproj"
readonly REFERENCE_NOTICE="${REPOSITORY_ROOT}/Scripts/playable-airplay-notice.txt"

# Where the package sits is the project's answer rather than this script's. It is
# a local package today, so the path is in the project file; the day it arrives
# from a URL there is no path to read and this says so instead of guessing.
relative_path="$(sed -n 's/^[[:space:]]*relativePath = "\{0,1\}\([^";]*\)"\{0,1\};$/\1/p' "${PROJECT_FILE}" | head -1)"

if [ -z "${relative_path}" ]; then
    echo "The project names no local package path, so PlayableAirplay now arrives another way." >&2
    echo "Point this check at the resolved checkout before it can compare anything again." >&2
    exit 1
fi

# The path is relative to the directory holding the project, which is App.
package_notice="${REPOSITORY_ROOT}/App/${relative_path}/NOTICE"

if [ ! -f "${package_notice}" ]; then
    echo "PlayableAirplay carries no NOTICE at ${package_notice}." >&2
    echo "The project references the package there, so a build needs it there too." >&2
    exit 1
fi

if [ "${1:-}" = "--update" ]; then
    cp "${package_notice}" "${REFERENCE_NOTICE}"
    echo "Took ${package_notice} as the reference. Commit it with the notices it answers for."
    exit 0
fi

if diff -u "${REFERENCE_NOTICE}" "${package_notice}"; then
    echo "Notices: PlayableAirplay says what it said when THIRD-PARTY-NOTICES.md was last read against it."
    exit 0
fi

cat >&2 <<'MESSAGE'

PlayableAirplay's NOTICE has changed since the notices were last read against it.
The lines above are the difference, with the reference first.

Read what it says the package carries now, bring THIRD-PARTY-NOTICES.md in line,
and then run:

    Scripts/check-notices.sh --update

MESSAGE

exit 1
