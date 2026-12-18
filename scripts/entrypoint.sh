#!/bin/bash
set -euo pipefail

log() { printf '[astro-lite] %s\n' "$*"; }

# ---- Persistent layout (/data is mounted as a volume by CranL) ----
mkdir -p /data/.config /data/.cache /data/.local /data/.icewm \
         /data/Downloads /data/Desktop /data/Documents /data/Pictures /data/state

link_dir() {
    local dest="$1" src="$2"
    mkdir -p "$src"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        cp -a "$dest/." "$src/" 2>/dev/null || true
        rm -rf "$dest"
    fi
    ln -sfn "$src" "$dest"
}

link_dir /home/astro/.config   /data/.config
link_dir /home/astro/.cache    /data/.cache
link_dir /home/astro/.local    /data/.local
link_dir /home/astro/.icewm    /data/.icewm
link_dir /home/astro/Downloads /data/Downloads
link_dir /home/astro/Desktop   /data/Desktop
link_dir /home/astro/Documents /data/Documents
link_dir /home/astro/Pictures  /data/Pictures

# Seed IceWM menu once; user changes persist in /data/.icewm
if [ ! -f /data/.icewm/menu ] && [ -f /opt/astro/icewm/menu ]; then
    cp /opt/astro/icewm/menu /data/.icewm/menu
fi
if [ ! -f /data/Desktop/README.txt ]; then
    printf 'Files here persist across deploys (volume: /data).\n' > /data/Desktop/README.txt
fi

chown -R astro:astro /data
install -d -m 700 -o astro -g astro /tmp/runtime-astro

# ---- Public endpoint auth (HTTP Basic for noVNC) ----
VNC_USER="${VNC_USER:-admin}"
VNC_PW="${VNC_PW:-}"
if [ -z "$VNC_PW" ]; then
    VNC_PW="$(openssl rand -hex 8)"
    log "VNC_PW was not set - generated password: $VNC_PW"
fi
HASH="$(openssl passwd -apr1 "$VNC_PW")"
printf '%s:%s\n' "$VNC_USER" "$HASH" > /etc/nginx/.htpasswd
chown root:www-data /etc/nginx/.htpasswd
chmod 640 /etc/nginx/.htpasswd
log "noVNC Basic Auth user: $VNC_USER"

# ---- TigerVNC X server (RFB on loopback only) ----
runuser -u astro -- env HOME=/home/astro XDG_RUNTIME_DIR=/tmp/runtime-astro \
    Xtigervnc :1 \
        -geometry "${VNC_GEOMETRY:-1280x720}" \
        -depth "${VNC_DEPTH:-16}" \
        -rfbport 5901 \
        -localhost yes \
        -SecurityTypes None \
        -AlwaysShared \
        -AcceptKeyEvents -AcceptPointerEvents -AcceptSetDesktopSize \
        -noreset \
        -desktop "Astro Debian Lite" &
XVNC_PID=$!

for i in $(seq 1 100); do
    if [ -S /tmp/.X11-unix/X1 ]; then break; fi
    if ! kill -0 "$XVNC_PID" 2>/dev/null; then
        log "Xtigervnc exited during startup"
        exit 1
    fi
    sleep 0.1
done
if [ ! -S /tmp/.X11-unix/X1 ]; then
    log "X socket did not appear"
    exit 1
fi

# ---- RFB -> WebSocket on loopback; nginx is the public listener ----
runuser -u astro -- env HOME=/home/astro \
    websockify 127.0.0.1:6081 127.0.0.1:5901 >/tmp/websockify.log 2>&1 &
WS_PID=$!

nginx -g 'daemon off;' &
NGINX_PID=$!

# ---- Lightweight desktop + Falkon ----
runuser -u astro -- env HOME=/home/astro DISPLAY=:1 XDG_RUNTIME_DIR=/tmp/runtime-astro \
    AUTOSTART_BROWSER="${AUTOSTART_BROWSER:-1}" \
    dbus-run-session -- /opt/astro/session.sh >/tmp/session.log 2>&1 &
SESSION_PID=$!

cleanup() {
    log "shutting down"
    for pid in "$SESSION_PID" "$NGINX_PID" "$WS_PID" "$XVNC_PID"; do
        kill "$pid" 2>/dev/null || true
    done
    wait 2>/dev/null || true
}
trap cleanup EXIT TERM INT

log "ready: noVNC on :6080 (X display :1, ${VNC_GEOMETRY:-1280x720})"
wait -n "$XVNC_PID" "$WS_PID" "$NGINX_PID" "$SESSION_PID" || true
log "a core process exited - stopping container"
