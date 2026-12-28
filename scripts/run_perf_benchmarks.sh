#!/usr/bin/env bash

# Flutter Integration Performance Profiling Script
#
# Usage: run_perf_benchmarks.sh [--macos | --android | --ios | --web | --all]
#                               [--pages | --sheets] [--device <id>] [--gui]
#
# Runs the benchmarks of pages and of sheets, or only one of them. The script
# fails when a sheet misses its frame budget in all of its runs. Pages run once,
# so a stall of the machine can't be told from jank there: they only warn.
#
# CI runs the sheets on an Android emulator with a small screen. That has no real
# GPU, so only the build times count there. Before a release, also run it with
# --android on a real phone, which measures drawing and dropped frames too.
#
# Keep the app visible while it runs. Nothing is drawn, or measured, behind
# another window.
#
# macOS Desktop: Profiles native rendering performance with TimelineSummary
# Web (Chrome):  Runs E2E performance scenarios on Chrome Web Server

set -e

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m' # No Color

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
EXAMPLE_DIR="$PROJECT_ROOT/example"
DRIVER="test_driver/perf_driver.dart"

export PATH="$HOME/bin:$PATH"

# The Flutter version of the package, if FVM manages it. CI has only one.
FLUTTER=(flutter)
if command -v fvm &> /dev/null; then
  FLUTTER=(fvm flutter)
fi

# Runs the chosen benchmarks with the given options of `flutter drive`.
drive() {
  local suite target summary failed=0
  for suite in $SUITES; do
    case "$suite" in
      pages)
        target="integration_test/dismissible_perf_test.dart"
        summary="build/performance_summary.json"
        ;;
      sheets)
        target="integration_test/dismissible_sheet_perf_test.dart"
        summary="build/performance_summary_sheets.json"
        ;;
    esac
    # Otherwise a run that fails early would leave the results of the last one.
    rm -f "$summary"
    PERF_SUMMARY_FILE="$summary" "${FLUTTER[@]}" drive \
      --driver="$DRIVER" \
      --target="$target" \
      "$@" || failed=1
  done
  if [ "$failed" -ne 0 ]; then
    echo -e "${RED}✗ A benchmark failed, see above.${NC}"
    exit 1
  fi
}

echo -e "${BLUE}================================================================${NC}"
echo -e "${BOLD}${BLUE}   Dismissible Page - E2E Performance Benchmarking              ${NC}"
echo -e "${BLUE}================================================================${NC}\n"

cd "$EXAMPLE_DIR"

# 1. macOS Desktop Benchmark
run_macos() {
  echo -e "${YELLOW}▶ Running benchmark on macOS Desktop (--profile)...${NC}"
  drive -d macos --profile
  echo -e "${GREEN}✓ macOS Desktop benchmark completed!${NC}\n"
}

# 2. Chrome Web Benchmark
run_web() {
  local HEADLESS_FLAG="--headless"
  if [ "$GUI_MODE" = "true" ]; then
    HEADLESS_FLAG="--no-headless"
    echo -e "${YELLOW}▶ Running benchmark on Chrome Web (--profile, GUI mode)...${NC}"
  else
    echo -e "${YELLOW}▶ Running benchmark on Chrome Web (--profile, headless)...${NC}"
  fi

  if ! command -v chromedriver &> /dev/null; then
    echo -e "${YELLOW}chromedriver not found. Fetching ChromeDriver for macOS ARM64...${NC}"
    mkdir -p "$HOME/bin"
    curl -sSL "https://storage.googleapis.com/chrome-for-testing-public/156.0.8078.80/mac-arm64/chromedriver-mac-arm64.zip" -o /tmp/cd.zip
    unzip -q -o /tmp/cd.zip -d /tmp
    mv -f /tmp/chromedriver-mac-arm64/chromedriver "$HOME/bin/chromedriver"
    rm -rf /tmp/cd.zip /tmp/chromedriver-mac-arm64
    chmod +x "$HOME/bin/chromedriver"
    xattr -d com.apple.quarantine "$HOME/bin/chromedriver" 2>/dev/null || true
  fi

  # Start ChromeDriver in background on port 4444
  chromedriver --port=4444 &
  CHROMEDRIVER_PID=$!

  cleanup() {
    kill "$CHROMEDRIVER_PID" 2>/dev/null || true
  }
  trap cleanup EXIT

  sleep 1

  drive -d web-server --browser-name=chrome "$HEADLESS_FLAG" --profile

  cleanup
  trap - EXIT
  echo -e "${GREEN}✓ Chrome Web benchmark completed!${NC}\n"
}

# 3. iOS Benchmark
run_ios() {
  echo -e "${YELLOW}▶ Running on iOS Simulator...${NC}"
  UDID=$(xcrun simctl list devices available 'iPhone' 2>/dev/null | grep -m 1 -E 'iPhone [0-9]+' | awk -F '[()]' '{print $2}' || true)
  if [ -z "$UDID" ]; then
    echo -e "${RED}No available iPhone simulator found.${NC}"
    exit 1
  fi
  # Simulators only run debug builds, so sheets don't fail here.
  drive -d "$UDID"
  echo -e "${GREEN}✓ iOS test completed!${NC}\n"
}

# 4. Android Benchmark, on a real phone unless --device names an emulator
run_android() {
  local ADB DEVICE="$DEVICE_ID"
  ADB="$(command -v adb || echo "${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb")"
  if [ -z "$DEVICE" ]; then
    DEVICE=$("$ADB" devices | awk '$2 == "device" && $1 !~ /^emulator-/ {print $1}')
    if [ "$(wc -w <<< "$DEVICE")" -gt 1 ]; then
      echo -e "${RED}Several Android phones found. Choose one with --device <id>:${NC}"
      echo "$DEVICE"
      exit 1
    fi
  fi
  if [ -z "$DEVICE" ]; then
    echo -e "${RED}No Android phone found. Connect one with USB debugging.${NC}"
    exit 1
  fi
  echo -e "${YELLOW}▶ Running benchmark on Android $DEVICE (--profile)...${NC}"
  # Nothing is drawn while the screen is off. A screen lock stays locked.
  "$ADB" -s "$DEVICE" shell input keyevent KEYCODE_WAKEUP
  "$ADB" -s "$DEVICE" shell wm dismiss-keyguard
  if [[ "$DEVICE" == emulator-* ]]; then
    export PERF_BUILD_ONLY=true
  fi
  # With DDS, the driver loses its connection during the benchmark of pages.
  drive -d "$DEVICE" --profile --no-dds
  echo -e "${GREEN}✓ Android benchmark completed!${NC}\n"
}

TARGET="--macos"
GUI_MODE="false"
SUITES="pages sheets"
DEVICE_ID=""

while [ $# -gt 0 ]; do
  case "$1" in
    --web|--chrome|--ios|--macos|--android|--all)
      TARGET="$1"
      ;;
    --pages|--sheets)
      SUITES="${1#--}"
      ;;
    --device)
      DEVICE_ID="${2:?--device needs an id}"
      shift
      ;;
    --gui|--no-headless)
      GUI_MODE="true"
      ;;
    --headless)
      GUI_MODE="false"
      ;;
    *)
      echo -e "${RED}Unknown option: $1${NC}"
      exit 1
      ;;
  esac
  shift
done

case "$TARGET" in
  --web|--chrome)
    run_web
    ;;
  --ios)
    run_ios
    ;;
  --android)
    run_android
    ;;
  --all)
    run_macos
    run_web
    ;;
  --macos|*)
    run_macos
    ;;
esac

echo -e "${GREEN}================================================================${NC}"
echo -e "${GREEN}   Benchmark run completed! Results saved to example/build/     ${NC}"
echo -e "${GREEN}================================================================${NC}"
