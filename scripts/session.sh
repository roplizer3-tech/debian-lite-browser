#!/bin/sh
set -u
export HOME=/home/astro
export DISPLAY=:1
export XDG_RUNTIME_DIR=/tmp/runtime-astro
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_DATA_HOME="$HOME/.local/share"
export GTK_THEME="${GTK_THEME:-Adwaita:dark}"

# Keyboard layouts: US + Arabic, toggle with Alt+Shift. Fixes missing/mismapped
# keys in noVNC by giving Xtigervnc a complete XKB keymap (xkb-data).
setxkbmap -layout us,ara -option grp:alt_shift_toggle,grp_led:scroll >/tmp/setxkb.log 2>&1 || true

# Clipboard bridge between noVNC and X applications (copy/paste both ways)
autocutsel -selection CLIPBOARD -fork >/tmp/autocutsel.log 2>&1 || true

# Root background fallback (pcmanfm desktop applies the configured wallpaper too)
if [ -f /opt/astro/wallpaper.png ] && command -v feh >/dev/null 2>&1; then
    feh --bg-fill /opt/astro/wallpaper.png >/dev/null 2>&1 || true
fi

# ---- Openbox window manager ----
openbox --replace >/tmp/openbox.log 2>&1 &
OB_PID=$!
sleep 0.6

# ---- tint2 panel (taskbar, clock, systray) ----
if [ -f /data/.config/tint2/tint2rc ]; then
    tint2 -c /data/.config/tint2/tint2rc >/tmp/tint2.log 2>&1 &
else
    tint2 >/tmp/tint2.log 2>&1 &
fi

# ---- pcmanfm desktop (wallpaper, desktop shortcuts, desktop right-click) ----
pcmanfm --desktop --profile astro >/tmp/pcmanfm.log 2>&1 &
sleep 0.5

# ---- Browser + desktop apps ----
if [ "${AUTOSTART_BROWSER:-1}" = "1" ]; then
    /opt/astro/start-browser.sh >/tmp/browser.log 2>&1 &
fi

wait "$OB_PID"
