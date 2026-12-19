#!/bin/sh
# OpenCode TUI launcher for the desktop menu / terminal.
export HOME=/home/astro
export TERM=xterm-256color
export PATH="/usr/local/bin:$PATH"
cd /data/workspace 2>/dev/null || cd "$HOME" || true

SERVER_URL="${OPENCODE_SERVER_URL:-http://127.0.0.1:4096}"
if [ -n "${OPENCODE_PASSWORD:-}" ] && curl -fsS -u "opencode:${OPENCODE_PASSWORD}" "${SERVER_URL}/api/info" >/dev/null 2>&1; then
    exec /usr/local/bin/opencode --server "$SERVER_URL" "$@"
fi
exec /usr/local/bin/opencode "$@"
