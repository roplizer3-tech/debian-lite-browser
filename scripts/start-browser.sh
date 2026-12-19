#!/bin/sh
export HOME=/home/astro
export DISPLAY=:1
export XDG_RUNTIME_DIR=/tmp/runtime-astro
export LIBGL_ALWAYS_SOFTWARE=1
export MOZ_CRASHREPORTER_DISABLE=1

PROFILE=/home/astro/.mozilla/firefox/astro
mkdir -p "$PROFILE"
if [ ! -f "$PROFILE/user.js" ] && [ -f /opt/astro/firefox-user.js ]; then
    cp /opt/astro/firefox-user.js "$PROFILE/user.js"
fi
# Remove stale profile locks left by a previous container (safe at boot: no Firefox yet)
rm -f "$PROFILE/lock" "$PROFILE/.parentlock" "$PROFILE/lock.parent" 2>/dev/null || true
sleep 0.3

# Start Firefox ESR, then maximize its window so the browser fills the desktop
# (the IceWM taskbar stays visible and the desktop menu remains reachable).
firefox-esr --no-remote --profile "$PROFILE" "file:///opt/astro/start.html" >/tmp/firefox.log 2>&1 &
FF_PID=$!
i=0
while [ "$i" -lt 80 ]; do
    if wmctrl -l 2>/dev/null | grep -q "Mozilla Firefox"; then
        wmctrl -r "Mozilla Firefox" -b add,maximized_vert,maximized_horz >/dev/null 2>&1 || true
        break
    fi
    i=$((i + 1))
    sleep 0.25
done

wait "$FF_PID"
