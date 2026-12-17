#!/bin/bash
# Open the prepared build-18 game in the iPhone simulator.
set -euo pipefail
PROJECT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
APP_PATH="$PROJECT_DIR/build/dec07-simulator/SpaceWarpPreview.app"
SIM_DEVICE="${SPACE_WARP_SIMULATOR_DEVICE:-${1:-15563733-3292-478B-88B5-78E2F8ADB7B2}}"
if [[ ! -d "$APP_PATH" ]]; then
    printf 'The simulator app has not been prepared. See build/dec07-simulator/ for build logs.\n'
    exit 1
fi
codesign --verify --deep --strict "$APP_PATH"
xcrun simctl boot "$SIM_DEVICE" >/dev/null 2>&1 || true
xcrun simctl bootstatus "$SIM_DEVICE" -b
open -a Simulator --args -CurrentDeviceUDID "$SIM_DEVICE"
BUNDLE_ID=com.walgak.alieninvasion.simpreview
INSTALLED_APP="$(xcrun simctl get_app_container "$SIM_DEVICE" "$BUNDLE_ID" app 2>/dev/null || true)"
if [[ -z "$INSTALLED_APP" ]] || \
    ! cmp -s "$APP_PATH/AlienInvasion.pck" "$INSTALLED_APP/AlienInvasion.pck" || \
    ! cmp -s "$APP_PATH/AlienInvasion" "$INSTALLED_APP/AlienInvasion"; then
    xcrun simctl install "$SIM_DEVICE" "$APP_PATH"
fi
# Simulator practice has its own local record and opens directly at Home.
SIMCTL_CHILD_ALIEN_SAVE_PATH='user://simulator-flight-record.cfg' \
SIMCTL_CHILD_SPACE_WARP_SOFTWARE_SIMPLE_MATERIALS='1' \
    xcrun simctl launch "$SIM_DEVICE" "$BUNDLE_ID"
printf '\nSpace Warp build 18 launched in Simulator. A cold start can take several minutes on the software renderer.\n'
