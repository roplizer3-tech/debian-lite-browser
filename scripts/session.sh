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

if [ "${AUTOSTART_BROWSER:-1}" = "1" ]; then
    /opt/astro/start-browser.sh >/tmp/browser.log 2>&1 &
fi

wait "$ICEWM_PID"
