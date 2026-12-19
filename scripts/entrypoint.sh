#!/bin/bash
set -euo pipefail

log() { printf '[astro-lite] %s\n' "$*"; }

# ---- Persistent layout (/data is mounted as a named CranL volume) ----
mkdir -p /data/.config /data/.cache /data/.local /data/.icewm \
         /data/Downloads /data/Desktop /data/Documents /data/Pictures /data/state \
         /data/workspace /data/.config/opencode /data/.local/state \
         /data/.mozilla/firefox/astro
touch /data/.bash_history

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
link_dir /home/astro/workspace /data/workspace
link_dir /home/astro/.mozilla  /data/.mozilla
ln -sfn /data/.bash_history /home/astro/.bash_history

# Seed Firefox profile prefs once; browser data (bookmarks, history, cookies, logins)
# lives in /data/.mozilla and persists across deploys.
if [ ! -f /data/.mozilla/firefox/astro/user.js ] && [ -f /opt/astro/firefox-user.js ]; then
    cp /opt/astro/firefox-user.js /data/.mozilla/firefox/astro/user.js
fi

# Seed IceWM menu once; user changes persist in /data/.icewm
if [ ! -f /data/.icewm/menu ] && [ -f /opt/astro/icewm/menu ]; then
    cp /opt/astro/icewm/menu /data/.icewm/menu
fi
if [ ! -f /data/Desktop/README.txt ]; then
    printf 'Files here persist across deploys (volume: /data).\n' > /data/Desktop/README.txt
fi

# Seed OpenCode global config once (persists in the volume afterwards)
OC_CFG_DIR="/data/.config/opencode"
if [ ! -f "$OC_CFG_DIR/opencode.json" ] && [ ! -f "$OC_CFG_DIR/opencode.jsonc" ]; then
    cat > "$OC_CFG_DIR/opencode.json" <<'JSON'
{
  "$schema": "https://opencode.ai/config.json",
  "update": "disable",
  "formatter": true
}
JSON
fi
if [ ! -f /data/workspace/README.md ]; then
    cat > /data/workspace/README.md <<'MD'
# Workspace

This folder (/data/workspace) is stored on the persistent CranL volume (`/data`) and survives deploys and restarts.

## OpenCode

- Desktop menu -> **OpenCode (Terminal)** opens the TUI connected to the local server (`http://127.0.0.1:4096`).
- Desktop menu -> **OpenCode Web** opens the browser UI (login: `opencode` + `OPENCODE_PASSWORD`).
- CLI: `opencode --server http://127.0.0.1:4096`, `opencode run "..."`, `opencode --version`.
- Model providers are read from environment variables set on the app, e.g. `OPENROUTER_API_KEY`, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`.
- Config: `/data/.config/opencode/opencode.json` (persistent). Sessions/data: `/data/.local/share/opencode` (persistent).
MD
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
mkdir -p /tmp/.X11-unix
chmod 1777 /tmp/.X11-unix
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

# ---- OpenCode server (localhost only; used by TUI + Web UI inside the desktop) ----
OPENCODE_PORT="${OPENCODE_PORT:-4096}"
OPENCODE_PW_FILE=/data/state/opencode_password
if [ -z "${OPENCODE_PASSWORD:-}" ]; then
    if [ -s "$OPENCODE_PW_FILE" ]; then
        OPENCODE_PASSWORD="$(cat "$OPENCODE_PW_FILE")"
    else
        OPENCODE_PASSWORD="$(openssl rand -hex 12)"
        log "OPENCODE_PASSWORD was not set - generated and saved to /data/state/opencode_password"
    fi
fi
printf '%s' "$OPENCODE_PASSWORD" > "$OPENCODE_PW_FILE"
chown astro:astro "$OPENCODE_PW_FILE"
chmod 600 "$OPENCODE_PW_FILE"

OC_PID=""
if [ "${OPENCODE_SERVE:-1}" = "1" ]; then
    runuser -u astro -- env \
        HOME=/home/astro \
        XDG_RUNTIME_DIR=/tmp/runtime-astro \
        XDG_CONFIG_HOME=/home/astro/.config \
        XDG_DATA_HOME=/home/astro/.local/share \
        XDG_CACHE_HOME=/home/astro/.cache \
        OPENCODE_PASSWORD="$OPENCODE_PASSWORD" \
        OPENCODE_SERVER_URL="http://127.0.0.1:${OPENCODE_PORT}" \
        OPENCODE_MODEL="${OPENCODE_MODEL:-}" \
        OPENROUTER_API_KEY="${OPENROUTER_API_KEY:-}" \
        OPENAI_API_KEY="${OPENAI_API_KEY:-}" \
        ANTHROPIC_API_KEY="${ANTHROPIC_API_KEY:-}" \
        GEMINI_API_KEY="${GEMINI_API_KEY:-}" \
        /usr/local/bin/opencode serve --hostname 127.0.0.1 --port "$OPENCODE_PORT" \
        >/tmp/opencode-serve.log 2>&1 &
    OC_PID=$!
    for i in $(seq 1 100); do
        if curl -fsS -u "opencode:${OPENCODE_PASSWORD}" "http://127.0.0.1:${OPENCODE_PORT}/api/info" >/dev/null 2>&1; then
            log "OpenCode server ready on 127.0.0.1:${OPENCODE_PORT}"
            break
        fi
        if ! kill -0 "$OC_PID" 2>/dev/null; then
            log "OpenCode server exited during startup (see /tmp/opencode-serve.log)"
            break
        fi
        sleep 0.2
    done
fi

# ---- Lightweight desktop + Falkon + OpenCode TUI/Web shortcuts ----
runuser -u astro -- env \
    HOME=/home/astro DISPLAY=:1 XDG_RUNTIME_DIR=/tmp/runtime-astro \
    OPENCODE_PASSWORD="$OPENCODE_PASSWORD" \
    OPENCODE_SERVER_URL="http://127.0.0.1:${OPENCODE_PORT}" \
    OPENCODE_MODEL="${OPENCODE_MODEL:-}" \
    OPENROUTER_API_KEY="${OPENROUTER_API_KEY:-}" \
    OPENAI_API_KEY="${OPENAI_API_KEY:-}" \
    ANTHROPIC_API_KEY="${ANTHROPIC_API_KEY:-}" \
    GEMINI_API_KEY="${GEMINI_API_KEY:-}" \
    AUTOSTART_BROWSER="${AUTOSTART_BROWSER:-1}" \
    dbus-run-session -- /opt/astro/session.sh >/tmp/session.log 2>&1 &
SESSION_PID=$!

cleanup() {
    log "shutting down"
    for pid in "$SESSION_PID" "$NGINX_PID" "$WS_PID" "$XVNC_PID" ${OC_PID:+"$OC_PID"}; do
        kill "$pid" 2>/dev/null || true
    done
    wait 2>/dev/null || true
}
trap cleanup EXIT TERM INT

log "ready: noVNC on :6080 (X display :1, ${VNC_GEOMETRY:-1280x720})"
wait -n "$XVNC_PID" "$WS_PID" "$NGINX_PID" "$SESSION_PID" || true
log "a core process exited - stopping container"
