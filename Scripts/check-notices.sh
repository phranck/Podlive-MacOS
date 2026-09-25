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
#  This keeps a reviewed copy of that package's NOTICE. For a local package it
#  compares the file directly. For an SPM release it binds that copy to the
#  exact resolved version and revision, so an upgrade requires another review.
#
#  Nothing is derived from the notice automatically, because it is prose written
#  for a person and a parser would answer changes in wording as though they were
#  changes in what ships.
#
#      Scripts/check-notices.sh
#      PLAYABLE_AIRPLAY_CHECKOUT=/path/to/clone Scripts/check-notices.sh --update
#
#  Copyright © 2026 LAYERED. All rights reserved.
#

set -euo pipefail

readonly REPOSITORY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_FILE="${REPOSITORY_ROOT}/App/Podlive.xcodeproj/project.pbxproj"
readonly REFERENCE_NOTICE="${REPOSITORY_ROOT}/Scripts/playable-airplay-notice.txt"
readonly RESOLVED_FILE="${REPOSITORY_ROOT}/App/Podlive.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
readonly RELEASE_FILE="${REPOSITORY_ROOT}/Scripts/playable-airplay-release.json"

# A local development reference can compare the package's NOTICE directly.
relative_path="$(sed -n 's/^[[:space:]]*relativePath = "\{0,1\}\([^";]*\)"\{0,1\};$/\1/p' "${PROJECT_FILE}" | head -1)"

if [ -n "${relative_path}" ]; then
    package_notice="${REPOSITORY_ROOT}/App/${relative_path}/NOTICE"

    if [ ! -f "${package_notice}" ]; then
        echo "PlayableAirplay carries no NOTICE at ${package_notice}." >&2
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

    echo "PlayableAirplay's NOTICE changed; review THIRD-PARTY-NOTICES.md and run --update." >&2
    exit 1
fi

# A released package has no sibling checkout. Keep the reviewed NOTICE and the
# exact SPM revision together; a changed version or revision fails this gate
# until somebody reads that release's NOTICE and updates the review record.
if ! grep -q 'repositoryURL = "https://github.com/phranck/PlayableAirplay.git";' "${PROJECT_FILE}"; then
    echo "The project names neither a local nor the expected GitHub PlayableAirplay package." >&2
    exit 1
fi

if [ "${1:-}" = "--update" ]; then
    checkout="${PLAYABLE_AIRPLAY_CHECKOUT:-}"
    if [ -z "${checkout}" ] || [ ! -d "${checkout}/.git" ]; then
        echo "Set PLAYABLE_AIRPLAY_CHECKOUT to a local clone of the tagged package for --update." >&2
        exit 1
    fi
    python3 - "${RESOLVED_FILE}" "${RELEASE_FILE}" "${REFERENCE_NOTICE}" "${checkout}" <<'PY'
import hashlib
import json
import subprocess
import sys
from pathlib import Path

resolved, release_file, notice_file, checkout = map(Path, sys.argv[1:])
pins = json.loads(resolved.read_text())["pins"]
pin = next(pin for pin in pins if pin["identity"] == "playableairplay")
version, revision = pin["state"]["version"], pin["state"]["revision"]
tag_revision = subprocess.check_output(
    ["git", "-C", str(checkout), "rev-parse", f"v{version}^{{commit}}"], text=True
).strip()
if tag_revision != revision:
    raise SystemExit(f"v{version} points to {tag_revision}, but SPM resolved {revision}")
notice = subprocess.check_output(
    ["git", "-C", str(checkout), "show", f"v{version}:NOTICE"]
)
notice_file.write_bytes(notice)
release_file.write_text(json.dumps({
    "version": version,
    "revision": revision,
    "noticeSHA256": hashlib.sha256(notice).hexdigest(),
}, indent=2) + "\n")
print(f"Recorded PlayableAirplay v{version} ({revision}) and its NOTICE for review.")
PY
    exit 0
fi

python3 - "${PROJECT_FILE}" "${RESOLVED_FILE}" "${RELEASE_FILE}" "${REFERENCE_NOTICE}" <<'PY'
import hashlib
import json
import re
import sys
from pathlib import Path

project, resolved, release_file, notice_file = map(Path, sys.argv[1:])
release = json.loads(release_file.read_text())
pins = json.loads(resolved.read_text())["pins"]
pin = next((pin for pin in pins if pin["identity"] == "playableairplay"), None)
if pin is None or pin["state"].get("version") != release["version"] or \
        pin["state"].get("revision") != release["revision"]:
    raise SystemExit("PlayableAirplay's resolved version differs from the reviewed NOTICE release.")
package = re.search(r'XCRemoteSwiftPackageReference "PlayableAirplay" \*/ = \{(.*?)\n\t\t\};',
                    project.read_text(), re.S)
if not package or "kind = exactVersion;" not in package.group(1) or \
        f'version = {release["version"]};' not in package.group(1):
    raise SystemExit("The Xcode project must pin the reviewed PlayableAirplay version exactly.")
if hashlib.sha256(notice_file.read_bytes()).hexdigest() != release["noticeSHA256"]:
    raise SystemExit("The reviewed PlayableAirplay NOTICE copy changed without a release review.")
print(f'Notices: reviewed PlayableAirplay v{release["version"]} '
      f'({release["revision"][:12]}) is pinned in Xcode and Package.resolved.')
PY
