#!/bin/bash
set -euo pipefail

# Installer for Order of the Sinking Star on macOS (Apple Silicon / Intel) via DAISY v1.2.
# Requires:
#   - Your legally owned Windows Steam files for Order of the Sinking Star (AppID 499170)
#   - Steam for Mac (logged into your own Steam account)
#   - DAISY v1.2 installed at /Applications/DAISY.app (https://github.com/nullmoth/daisy/releases)
#   - Apple Command Line Tools (xcode-select --install)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCH_FILE="$SCRIPT_DIR/patches/daisy-v1.2-sinking-star.patch"
DAISY_APP="${DAISY_APP:-/Applications/DAISY.app}"
APPS_DIR="${DAISY_APPS:-/Applications}"
[ -w "$APPS_DIR" ] || APPS_DIR="$HOME/Applications"
GAME_TITLE="Order of the Sinking Star"
GAME_APP="$APPS_DIR/$GAME_TITLE.app"
DAISY_SUPPORT="$HOME/Library/Application Support/DAISY"
GAME_DATA="$DAISY_SUPPORT/Games/$GAME_TITLE/data"
SAVES_REL="AppData/$GAME_TITLE"
VANILLA_BAK="$DAISY_SUPPORT/w64_vanilla_backup"

FPS=45
IDLE_FPS=15
IDLE_MS=2500
BG_FPS=10
OCC_FPS=5
REVERT_DAISY=0
GAME_SRC=""

usage() {
    cat <<EOF
Usage:
  ./install.sh [options] "/path/to/Order of the Sinking Star"
  ./install.sh --revert-daisy

Options:
  --fps <N>        Active FPS cap (default: 45; use 60 for 60 FPS, 0 for uncapped)
  --idle-fps <N>   Idle FPS cap when thinking between moves (default: 15; 0 to disable)
  --idle-ms <MS>   Milliseconds of no input before slowing down (default: 2500)
  --bg-fps <N>     FPS cap when another app is in front (default: 10)
  --occ-fps <N>    FPS cap when minimized/hidden (default: 5)
  --revert-daisy   Restore vanilla /Applications/DAISY.app from backup and exit
  -h, --help       Show this help
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --fps) FPS="$2"; shift 2 ;;
        --idle-fps) IDLE_FPS="$2"; shift 2 ;;
        --idle-ms) IDLE_MS="$2"; shift 2 ;;
        --bg-fps) BG_FPS="$2"; shift 2 ;;
        --occ-fps) OCC_FPS="$2"; shift 2 ;;
        --revert-daisy) REVERT_DAISY=1; shift ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "Unknown option: $1" >&2; usage; exit 1 ;;
        *) GAME_SRC="$1"; shift ;;
    esac
done

if [ "$REVERT_DAISY" -eq 1 ]; then
    if [ ! -d "$VANILLA_BAK" ]; then
        echo "No vanilla DAISY backup found at: $VANILLA_BAK" >&2
        exit 1
    fi
    cp -f "$VANILLA_BAK"/* "$DAISY_APP/Contents/Resources/kit/w64/"
    codesign -s - -f "$DAISY_APP"
    codesign -v "$DAISY_APP"
    echo "Restored and re-signed $DAISY_APP."
    exit 0
fi

if [ -z "$GAME_SRC" ]; then
    usage
    exit 1
fi

# 1. Pre-flight checks
if [ ! -f "$PATCH_FILE" ]; then
    echo "ERROR: Patch file not found: $PATCH_FILE" >&2
    exit 1
fi

if [ ! -x "$DAISY_APP/Contents/Resources/convert.sh" ]; then
    echo "ERROR: DAISY.app not found at $DAISY_APP" >&2
    echo "Download DAISY v1.2 from: https://github.com/nullmoth/daisy/releases" >&2
    exit 1
fi

if ! xcode-select -p >/dev/null 2>&1 || ! xcrun -f clang >/dev/null 2>&1; then
    echo "ERROR: Apple Command Line Tools are required. Run: xcode-select --install" >&2
    exit 1
fi

if [ ! -d "$GAME_SRC" ]; then
    echo "ERROR: Game folder not found: $GAME_SRC" >&2
    exit 1
fi

if [ ! -f "$GAME_SRC/sinking_star.exe" ]; then
    FOUND_EXE="$(find "$GAME_SRC" -maxdepth 2 -iname 'sinking_star.exe' | head -1 || true)"
    if [ -n "$FOUND_EXE" ]; then
        GAME_SRC="$(dirname "$FOUND_EXE")"
    else
        echo "ERROR: sinking_star.exe not found in $GAME_SRC" >&2
        echo "Point this script at your Steam Windows folder for Order of the Sinking Star." >&2
        exit 1
    fi
fi

# 2. Patch DAISY.app (idempotent, with automatic backup)
KIT_DIR="$DAISY_APP/Contents/Resources/kit"
W64_DIR="$KIT_DIR/w64"

if patch -p1 -R -C -t -s -d "$KIT_DIR" -i "$PATCH_FILE" >/dev/null 2>&1; then
    echo "[1/5] DAISY patches already applied."
else
    echo "[1/5] Backing up vanilla DAISY files and applying patches..."
    if [ ! -d "$VANILLA_BAK" ]; then
        mkdir -p "$VANILLA_BAK"
        for f in d3d11.m d3d12.h d9glue.m game.m k32.c pro.c steam64.m user32.m w64.h; do
            cp -p "$W64_DIR/$f" "$VANILLA_BAK/$f"
        done
    fi
    if ! patch -p1 -N -C -t -d "$KIT_DIR" -i "$PATCH_FILE" >/dev/null 2>&1; then
        echo "ERROR: Patch did not apply cleanly to $DAISY_APP." >&2
        echo "This patch targets DAISY v1.2 (nullmoth/daisy commit 886245e9)." >&2
        exit 1
    fi
    patch -p1 -N -t -d "$KIT_DIR" -i "$PATCH_FILE"
    codesign -s - -f "$DAISY_APP"
    codesign -v "$DAISY_APP"
    echo "      Patched and re-signed $DAISY_APP."
fi

# 3. Back up existing saves before DAISY conversion (convert.sh replaces data/)
SAVE_BAK=""
if [ -d "$GAME_DATA/$SAVES_REL" ]; then
    SAVE_BAK="$(mktemp -d /tmp/sinking_star_saves.XXXXXX)"
    cp -R "$GAME_DATA/$SAVES_REL" "$SAVE_BAK/"
    echo "[2/5] Backed up existing save files."
else
    echo "[2/5] No existing saves found (fresh install)."
fi

# 4. Run DAISY conversion
echo "[3/5] Converting Order of the Sinking Star for Mac (this takes a few minutes)..."
DAISY_TITLE="$GAME_TITLE" DAISY_APPS="$APPS_DIR" "$DAISY_APP/Contents/Resources/convert.sh" "$GAME_SRC"

if [ ! -d "$GAME_APP" ]; then
    echo "ERROR: Expected converted app at $GAME_APP, but it was not created." >&2
    exit 1
fi

# 5. Restore saves + write steam_appid.txt
echo "[4/5] Writing steam_appid.txt (499170) and restoring saves..."
mkdir -p "$GAME_DATA"
printf '499170\n' > "$GAME_DATA/steam_appid.txt"
if [ -n "$SAVE_BAK" ] && [ -d "$SAVE_BAK/$GAME_TITLE" ]; then
    mkdir -p "$GAME_DATA/AppData"
    rm -rf "$GAME_DATA/$SAVES_REL"
    cp -R "$SAVE_BAK/$GAME_TITLE" "$GAME_DATA/$SAVES_REL"
    rm -rf "$SAVE_BAK"
    echo "      Restored existing save files."
fi

# 6. Configure adaptive FPS defaults in Info.plist and re-sign
echo "[5/5] Setting FPS/power defaults (${FPS} active / ${IDLE_FPS} idle / ${BG_FPS} bg / ${OCC_FPS} hidden) and signing..."
PLIST="$GAME_APP/Contents/Info.plist"
python3 - "$PLIST" "$FPS" "$IDLE_FPS" "$IDLE_MS" "$BG_FPS" "$OCC_FPS" <<'PY'
import plistlib, sys
plist_path, fps, idle_fps, idle_ms, bg_fps, occ_fps = sys.argv[1:7]
with open(plist_path, "rb") as fp:
    pl = plistlib.load(fp)
pl["LSEnvironment"] = {
    "DAISY_FPS": str(fps),
    "DAISY_IDLE_FPS": str(idle_fps),
    "DAISY_IDLE_MS": str(idle_ms),
    "DAISY_BG_FPS": str(bg_fps),
    "DAISY_OCC_FPS": str(occ_fps),
}
with open(plist_path, "wb") as fp:
    plistlib.dump(pl, fp)
PY

plutil -lint "$PLIST" >/dev/null
codesign -s - -f "$GAME_APP"
codesign -v "$GAME_APP"

cat <<EOF

Done! Installed at:
  $GAME_APP

How to play:
  1. Open Steam for Mac and make sure you're logged in.
  2. Double-click "$GAME_TITLE" in $APPS_DIR.
  3. On your first run, shaders convert automatically in the background (brief pauses the first time you see an area, then cached forever).
  4. Tip for fanless MacBook Airs: in the in-game Escape menu, choose "Very Performance" graphics for the coolest temperatures.
EOF
