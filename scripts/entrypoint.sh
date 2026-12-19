#!/bin/bash
set -euo pipefail

log() { printf '[astro-lite] %s\n' "$*"; }

DESKTOP_LAYOUT_VERSION="openbox-4"

# ---- Persistent layout (/data is mounted as a named CranL volume) ----
mkdir -p /data/.config /data/.cache /data/.local \
         /data/.config/openbox /data/.config/tint2 /data/.config/pcmanfm/astro \
         /data/Downloads /data/Desktop /data/Documents /data/Pictures /data/Templates /data/state \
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
link_dir /home/astro/Downloads /data/Downloads
link_dir /home/astro/Desktop   /data/Desktop
link_dir /home/astro/Documents /data/Documents
link_dir /home/astro/Pictures  /data/Pictures
link_dir /home/astro/Templates /data/Templates
link_dir /home/astro/workspace /data/workspace
link_dir /home/astro/.mozilla  /data/.mozilla
ln -sfn /data/.bash_history /home/astro/.bash_history

# ---- Seed desktop layout (Openbox + tint2 + pcmanfm + shortcuts) ----
# Applied once per layout version; afterwards user edits in /data persist.
if [ "$(cat /data/state/desktop_layout_version 2>/dev/null || true)" != "$DESKTOP_LAYOUT_VERSION" ]; then
    if [ -f /opt/astro/openbox/menu.xml ]; then
        cp /opt/astro/openbox/menu.xml /data/.config/openbox/menu.xml
    fi
    if [ -f /etc/xdg/openbox/rc.xml ]; then
        cp /etc/xdg/openbox/rc.xml /data/.config/openbox/rc.xml
        # Use our seeded menu.xml only (no Debian debian-menu.xml warning)
        sed -i '\|/var/lib/openbox/debian-menu.xml|d' /data/.config/openbox/rc.xml
        # Prefer a dark Openbox titlebar theme when available
        for theme in NightIM2 Onyx ShadeGray; do
            if [ -d "/usr/share/themes/$theme/openbox-3" ]; then
                sed -i "s|<name>Clearlooks</name>|<name>$theme</name>|" /data/.config/openbox/rc.xml
                break
            fi
        done
    fi
    if [ -f /opt/astro/tint2/tint2rc ]; then
        cp /opt/astro/tint2/tint2rc /data/.config/tint2/tint2rc
    fi
    cp /opt/astro/pcmanfm/astro/pcmanfm.conf /data/.config/pcmanfm/astro/pcmanfm.conf 2>/dev/null || true
    cp /opt/astro/pcmanfm/astro/desktop-items-0.conf /data/.config/pcmanfm/astro/desktop-items-0.conf 2>/dev/null || true
    for f in /opt/astro/desktop/*.desktop; do
        [ -f "$f" ] || continue
        cp "$f" "/data/Desktop/$(basename "$f")"
        chmod +x "/data/Desktop/$(basename "$f")"
    done
    # Refresh Firefox defaults (new UI/perf prefs); browser data is untouched
    if [ -f /opt/astro/firefox-user.js ]; then
        cp /opt/astro/firefox-user.js /data/.mozilla/firefox/astro/user.js
    fi
    printf '%s' "$DESKTOP_LAYOUT_VERSION" > /data/state/desktop_layout_version
fi

# Fallback seeding if individual files are missing
[ -f /data/.config/openbox/menu.xml ] || cp /opt/astro/openbox/menu.xml /data/.config/openbox/menu.xml 2>/dev/null || true
[ -f /data/.config/tint2/tint2rc ] || cp /opt/astro/tint2/tint2rc /data/.config/tint2/tint2rc 2>/dev/null || true
[ -f /data/.config/pcmanfm/astro/desktop-items-0.conf ] || cp /opt/astro/pcmanfm/astro/desktop-items-0.conf /data/.config/pcmanfm/astro/desktop-items-0.conf 2>/dev/null || true
[ -f /data/.mozilla/firefox/astro/user.js ] || cp /opt/astro/firefox-user.js /data/.mozilla/firefox/astro/user.js 2>/dev/null || true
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

- Right-click desktop (Openbox menu) -> **OpenCode Web** opens the web UI (`http://127.0.0.1:4096`; click *Use password*, enter `OPENCODE_PASSWORD`).
- Right-click desktop -> **OpenCode (Terminal)** opens the TUI connected to the local service.
- Right-click desktop -> **OpenCode Mobile Pair (QR)** prints a public OpenTunnel pairing link and QR code (5 minutes, one-time) to connect the OpenCode mobile app or a mobile browser.
- CLI: `opencode`, `opencode --server http://127.0.0.1:4096`, `opencode pair --remote --yes`, `opencode --version`.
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
        -depth "${VNC_DEPTH:-24}" \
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
# --heartbeat pings clients so idle/proxied connections stay alive and dead ones drop cleanly.
# The supervisor restarts websockify automatically (noVNC reconnects) without restarting the desktop.
(
    while true; do
        runuser -u astro -- env HOME=/home/astro \
            websockify --heartbeat=20 127.0.0.1:6081 127.0.0.1:5901 >>/tmp/websockify.log 2>&1
        sleep 1
    done
) &
WS_SUP_PID=$!

nginx -g 'daemon off;' &
NGINX_PID=$!

# ---- OpenCode managed service (localhost; supports Web UI, TUI, pairing + mobile QR) ----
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

run_oc() {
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
        "$@"
}

if [ "${OPENCODE_SERVE:-1}" = "1" ]; then
    : > /tmp/opencode-serve.log
    # v2.6.4 managed service: one server shared by TUI, Web UI, pairing and the mobile app
    run_oc /usr/local/bin/opencode service set hostname 127.0.0.1 >>/tmp/opencode-serve.log 2>&1 || true
    run_oc /usr/local/bin/opencode service set port "$OPENCODE_PORT" >>/tmp/opencode-serve.log 2>&1 || true
    run_oc /usr/local/bin/opencode service set password "$OPENCODE_PASSWORD" >>/tmp/opencode-serve.log 2>&1 || true
    run_oc /usr/local/bin/opencode service start >>/tmp/opencode-serve.log 2>&1 || true
    for i in $(seq 1 120); do
        if curl -fsS -u "opencode:${OPENCODE_PASSWORD}" "http://127.0.0.1:${OPENCODE_PORT}/api/info" >/dev/null 2>&1; then
            log "OpenCode service ready on 127.0.0.1:${OPENCODE_PORT}"
            break
        fi
        sleep 0.25
    done
    if ! curl -fsS -u "opencode:${OPENCODE_PASSWORD}" "http://127.0.0.1:${OPENCODE_PORT}/api/info" >/dev/null 2>&1; then
        log "OpenCode service did not become ready (see /tmp/opencode-serve.log)"
    fi
fi

# ---- Full Openbox desktop + Firefox ESR + OpenCode shortcuts ----
runuser -u astro -- env \
    HOME=/home/astro DISPLAY=:1 XDG_RUNTIME_DIR=/tmp/runtime-astro \
    GTK_THEME="${GTK_THEME:-Adwaita:dark}" \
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
    for pid in "$SESSION_PID" "$NGINX_PID" "$WS_SUP_PID" "$XVNC_PID"; do
        kill "$pid" 2>/dev/null || true
    done
    pkill -f websockify 2>/dev/null || true
    wait 2>/dev/null || true
}
trap cleanup EXIT TERM INT

log "ready: noVNC on :6080 (X display :1, ${VNC_GEOMETRY:-1280x720})"
wait -n "$XVNC_PID" "$NGINX_PID" "$SESSION_PID" || true
log "a core process exited - stopping container"
