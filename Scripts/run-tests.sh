#!/usr/bin/env bash
#
#  run-tests.sh
#  Runs the unit tests.
#
#  The tests load into the running application, so they see its classes and the
#  methods its headers do not offer. That is why a test host is needed and why
#  this builds the application first, which is what `xcodebuild test` does on its
#  own once the scheme names the test target.
#
#  A name filter can be given, either a class or one test:
#
#      Scripts/run-tests.sh LWAudioStreamTapTests
#      Scripts/run-tests.sh LWAudioStreamTapTests/testTheTapSurvivesTwoThreadsDecidingAtOnce
#
#  The notices check runs first. It answers a question no test can, because what
#  it reads is a file in another repository, and this script is the gate every
#  change here goes through.
#
#  Copyright © 2026 LAYERED. All rights reserved.
#

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

Scripts/check-notices.sh

# Its own derived data, so a test run never disturbs the staging build that sits
# in ~/Applications and is what gets listened to.
derived=".build/tests"

arguments=(
    test
    -project App/Podlive.xcodeproj
    -scheme Podlive
    -destination 'platform=macOS,arch=arm64'
    -derivedDataPath "$derived"
)

if [ $# -gt 0 ]; then
    arguments+=(-only-testing:"PodliveTests/$1")
fi

# Only the lines worth reading. xcodebuild prints several hundred otherwise, and
# the result is four of them.
if xcodebuild "${arguments[@]}" 2>&1 | grep -E "error:|warning: .*PodliveTests|Test Case .*(failed|passed)|Executed [0-9]+ tests|TEST (SUCCEEDED|FAILED)"; then
    exit "${PIPESTATUS[0]}"
fi
