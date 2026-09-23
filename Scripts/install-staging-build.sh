#!/usr/bin/env bash
#
# Builds Podlive the way it ships, points that one build at staging, and installs it into
# ~/Applications.
#
# The Release configuration is what makes the app behave as it will for a listener: optimised Swift,
# no assertions, whole-module compilation. What it must not do on this machine is talk to the live
# backend, because a build started here registers a push installation, saves the current user and
# subscribes to the realtime channel against real people's data. PODLIVE_STAGING is what separates
# the two, it is read only by LWBackendSwitch.isStaging, and this script is the only thing that
# defines it. It is deliberately absent from the Xcode project, so nothing built from Xcode or from a
# release workflow can carry it.

set -euo pipefail

readonly REPOSITORY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_PATH="${REPOSITORY_ROOT}/App/Podlive.xcodeproj"
readonly SCHEME_NAME="Podlive"
readonly CONFIGURATION_NAME="Release"
readonly DERIVED_DATA_PATH="${REPOSITORY_ROOT}/.build/staging"
readonly BUILT_APP_PATH="${DERIVED_DATA_PATH}/Build/Products/${CONFIGURATION_NAME}/Podlive.app"
readonly INSTALLED_APP_PATH="${HOME}/Applications/Podlive.app"

# Replacing a bundle underneath a running process leaves that process reading files that are no
# longer there. Quitting it is not this script's decision to make, so it says so and stops.
if pgrep -f "${INSTALLED_APP_PATH}/Contents/MacOS/Podlive" > /dev/null; then
    echo "Podlive is running from ~/Applications. Quit it, then run this again." >&2
    exit 1
fi

echo "Building ${SCHEME_NAME}, ${CONFIGURATION_NAME} configuration, against staging."

xcodebuild \
    -project "${PROJECT_PATH}" \
    -scheme "${SCHEME_NAME}" \
    -configuration "${CONFIGURATION_NAME}" \
    -derivedDataPath "${DERIVED_DATA_PATH}" \
    GCC_PREPROCESSOR_DEFINITIONS='$(inherited) PODLIVE_STAGING=1' \
    build

if [ ! -d "${BUILT_APP_PATH}" ]; then
    echo "The build reported success and there is no bundle at ${BUILT_APP_PATH}." >&2
    exit 1
fi

mkdir -p "${HOME}/Applications"
rm -rf "${INSTALLED_APP_PATH}"
ditto "${BUILT_APP_PATH}" "${INSTALLED_APP_PATH}"

echo
echo "Installed ${INSTALLED_APP_PATH}"
echo "Configuration: ${CONFIGURATION_NAME}, backend: staging"

# Read back from the signature rather than from the source file, because what the sandbox grants is
# what was signed in. Without this entitlement the sender's socket bind fails with EPERM and AirPlay
# never starts, which looks from the app like a speaker that simply refused.
if codesign --display --entitlements - --xml "${INSTALLED_APP_PATH}" 2>/dev/null | grep -q "com.apple.security.network.server"; then
    echo "Entitlements: com.apple.security.network.server is signed in, so AirPlay can bind its sockets."
else
    echo "Entitlements: com.apple.security.network.server is missing, so AirPlay will not start." >&2
    exit 1
fi
