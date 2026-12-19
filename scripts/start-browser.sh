#!/bin/sh
export HOME=/home/astro
export DISPLAY=:1
export XDG_RUNTIME_DIR=/tmp/runtime-astro
export QT_QPA_PLATFORM=xcb
export QT_X11_NO_MITSHM=1
export LIBGL_ALWAYS_SOFTWARE=1
export QTWEBENGINE_DISABLE_SANDBOX=1
export QTWEBENGINE_CHROMIUM_FLAGS="${QTWEBENGINE_CHROMIUM_FLAGS:---no-sandbox --disable-gpu --disable-dev-shm-usage --disable-background-networking --disable-component-update --disable-sync --disable-translate --disable-features=TranslateUI,MediaRouter,OptimizationHints --renderer-process-limit=1 --num-raster-threads=1}"

mkdir -p "$HOME/.config/falkon" "$HOME/.cache/falkon"
sleep 0.3

# Start Falkon, then maximize its window so the browser fills the desktop
# (the IceWM taskbar stays visible and the desktop menu remains reachable).
falkon "file:///opt/astro/start.html" >/tmp/falkon.log 2>&1 &
FALKON_PID=$!
i=0
while [ "$i" -lt 60 ]; do
    if wmctrl -l 2>/dev/null | grep -q "Falkon"; then
        wmctrl -r "Falkon" -b add,maximized_vert,maximized_horz >/dev/null 2>&1 || true
        break
    fi
    i=$((i + 1))
    sleep 0.25
done

wait "$FALKON_PID"
