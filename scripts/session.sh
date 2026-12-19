#!/bin/sh
set -u
export HOME=/home/astro
export DISPLAY=:1
export XDG_RUNTIME_DIR=/tmp/runtime-astro
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_DATA_HOME="$HOME/.local/share"

icewm --replace >/tmp/icewm.log 2>&1 &
ICEWM_PID=$!
sleep 0.5

# Desktop background (falls back to a solid colour)
if [ -f /opt/astro/wallpaper.png ] && command -v feh >/dev/null 2>&1; then
    feh --bg-fill /opt/astro/wallpaper.png >/dev/null 2>&1 || xsetroot -solid "#101827" 2>/dev/null || true
else
    xsetroot -solid "#101827" 2>/dev/null || true
fi

if [ "${AUTOSTART_BROWSER:-1}" = "1" ]; then
    /opt/astro/start-browser.sh >/tmp/browser.log 2>&1 &
fi

wait "$ICEWM_PID"
