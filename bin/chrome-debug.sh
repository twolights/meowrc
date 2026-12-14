#!/bin/bash

# Launch Chrome with remote debugging enabled.
# Usage: chrome-debug.sh [-b BROWSER] [-p PORT] [-d PROFILE_DIR] [-- chrome-args...]

set -e

PORT=9222
PROFILE_DIR=""
BROWSER="canary"
UNSAFE_EXT_DEBUG=0

usage() {
    cat <<EOF
Usage: $(basename "$0") [-b BROWSER] [-p PORT] [-d PROFILE_DIR] [-u] [-- chrome-args...]

Options:
  -b BROWSER       canary (default), chrome, chromium, or a path to an executable.
                   Canary has its own dock icon and app name, so a debugging
                   session is easy to tell apart from everyday Chrome.
  -p PORT          Remote debugging port (default: 9222)
  -d PROFILE_DIR   User data directory (default: \$HOME/test/<browser>_debug_profile)
  -u               Enable unsafe extension debugging
  -h               Show this help message

Any arguments after -- are passed through to Chrome.
EOF
}

while getopts "b:p:d:uh" opt; do
    case "$opt" in
        b) BROWSER="$OPTARG" ;;
        p) PORT="$OPTARG" ;;
        d) PROFILE_DIR="$OPTARG" ;;
        u) UNSAFE_EXT_DEBUG=1 ;;
        h) usage; exit 0 ;;
        *) usage; exit 1 ;;
    esac
done
shift $((OPTIND - 1))

# Resolve BROWSER to an executable. A value containing / is used verbatim.
if [ "${BROWSER#*/}" != "$BROWSER" ]; then
    CHROME="$BROWSER"
    PROFILE_NAME="chrome"
else
    case "$BROWSER" in
        canary)   PROFILE_NAME="chrome_canary" ;;
        chrome)   PROFILE_NAME="chrome" ;;
        chromium) PROFILE_NAME="chromium" ;;
        *) echo "Error: unknown browser '$BROWSER' (use canary, chrome, chromium, or a path)" >&2; exit 1 ;;
    esac

    case "$(uname -s)" in
        Darwin)
            case "$BROWSER" in
                canary)   CHROME="/Applications/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary" ;;
                chrome)   CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" ;;
                chromium) CHROME="/Applications/Chromium.app/Contents/MacOS/Chromium" ;;
            esac
            ;;
        Linux)
            # Canary is macOS/Windows only; google-chrome-unstable is its Linux counterpart.
            case "$BROWSER" in
                canary)   CHROME=$(command -v google-chrome-unstable || true) ;;
                chrome)   CHROME=$(command -v google-chrome || command -v google-chrome-stable || true) ;;
                chromium) CHROME=$(command -v chromium || command -v chromium-browser || true) ;;
            esac
            ;;
        *)
            echo "Error: unsupported OS $(uname -s)" >&2
            exit 1
            ;;
    esac
fi

if [ ! -x "$CHROME" ]; then
    echo "Error: $BROWSER executable not found${CHROME:+ at $CHROME}" >&2
    if [ "$BROWSER" = canary ] && [ "$(uname -s)" = Darwin ]; then
        echo "Install it with: brew install --cask google-chrome@canary" >&2
    fi
    exit 1
fi

# Each browser keeps its own profile: a user-data-dir written by a newer Chrome
# is rejected by an older one.
: "${PROFILE_DIR:=$HOME/test/${PROFILE_NAME}_debug_profile}"
mkdir -p "$PROFILE_DIR"

echo "Starting $(basename "$CHROME") with remote debugging on port $PORT"
echo "Profile directory: $PROFILE_DIR"

CHROME_ARGS=(
    --remote-debugging-port="$PORT"
    '--remote-allow-origins=*'
    --user-data-dir="$PROFILE_DIR"
)

if [ "$UNSAFE_EXT_DEBUG" = 1 ]; then
    CHROME_ARGS+=(--enable-unsafe-extension-debugging)
fi

exec "$CHROME" "${CHROME_ARGS[@]}" "$@"
