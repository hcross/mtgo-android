#!/bin/bash
# ============================================================
# Launch MTGO with Wine
# ============================================================
# This script is designed to run inside a Wine environment
# (either in the Docker container or natively on Termux).
#
# For the Docker approach, this runs inside the container.
# For the native Termux approach (Hangover Wine), this runs
# directly on the phone.
# ============================================================

# --- Wine configuration ---
export WINEPREFIX="${WINEPREFIX:-$HOME/.wine}"
export WINEDEBUG="${WINEDEBUG:--all}"
export WINEDLLOVERRIDES="mscoree=n"

# --- .NET CLR tuning for stability under emulation ---
export COMPlus_JITMinOpts=1
export COMPlus_TieredCompilation=0
export COMPlus_gcConcurrent=0

MTGO_DIR="$WINEPREFIX/drive_c/Program Files (x86)/MTGO"
MTGO_EXE="$MTGO_DIR/MTGO.exe"
MTGO_BAK="$MTGO_DIR/MTGO.exe.bak"

# --- Verify MTGO is installed ---
if [ ! -f "$MTGO_EXE" ] && [ ! -f "$MTGO_BAK" ]; then
    echo "ERROR: MTGO.exe not found in $MTGO_DIR"
    echo "Run install-mtgo.sh first."
    exit 1
fi

# --- Apply patches if backup exists ---
if [ -f "$MTGO_BAK" ]; then
    SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
    if [ -f "$SCRIPT_DIR/patch_mtgo.py" ]; then
        echo "Applying patches..."
        python3 "$SCRIPT_DIR/patch_mtgo.py" --mtgo-dir "$MTGO_DIR"
        echo ""
    fi
fi

# --- Check display ---
if [ -z "$DISPLAY" ]; then
    echo "ERROR: No DISPLAY set."
    echo "Make sure X11/VNC is running."
    exit 1
fi

# --- Detect Wine binary ---
WINE="${WINE:-wine}"
if ! command -v "$WINE" &>/dev/null; then
    echo "ERROR: Wine not found at '$WINE'"
    exit 1
fi

echo "Starting MTGO..."
echo "  Wine:    $WINE"
echo "  Prefix:  $WINEPREFIX"
echo "  Display: $DISPLAY"
echo ""

exec "$WINE" "$MTGO_EXE" "$@"
