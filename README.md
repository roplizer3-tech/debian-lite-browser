# Astro Debian Lite — Openbox Desktop + Firefox + OpenCode (Mobile Ready)

Lightweight **Debian 13 (trixie)** cloud desktop for CranL apps:

- **Desktop:** full **Openbox** desktop — `tint2` panel (tasks, clock, systray), `pcmanfm` desktop manager (wallpaper, desktop shortcuts, right-click menu), `rofi` app launcher, `lxterminal`, `xterm`
- **Browser:** Firefox ESR (modern Gecko engine, persistent profile, renders all modern sites and OpenCode Web; replaced Falkon/QtWebEngine 6.8 which crashed on modern WASM apps)
- **Remote access:** TigerVNC + noVNC (`1.6.0`) behind nginx with HTTP Basic Auth, 24-bit color, websockify heartbeat + long-lived WebSocket proxy for stable connections
- **OpenCode v2.6.4:** preinstalled CLI running as the managed background **service** on `127.0.0.1:4096` — shared by TUI, Web UI, pairing, and **mobile/remote pairing** (`opencode pair --remote --yes` → public OpenTunnel link + QR code, works with the OpenCode mobile app or mobile browser)
- **Keyboard & clipboard:** XKB `us,ara` layouts (toggle `Alt+Shift`), `autocutsel` clipboard bridge between noVNC and X apps, noVNC reconnect + scale + compression tuned
- **Dev tools:** `git`, `ripgrep`, `curl`, `less`, `nano`, `openssh-client`, `wmctrl`, Python 3
- **Startup:** `tini` + shell entrypoint (no systemd bloat, no Docker-in-Docker)
- **Persistence:** whole `/data` volume keeps home config, Firefox profile, desktop config, workspace and OpenCode config/sessions/service state (named CranL volume or `create_docker_app volumes: ["/data"]`)

## Desktop

- **Right-click desktop** → Openbox menu:
  - **Firefox**, **OpenCode Web** (`http://127.0.0.1:4096`), **OpenCode (Terminal)** (TUI via `lxterminal`)
  - **OpenCode Mobile Pair (QR)** → creates a public OpenTunnel pairing link + QR code (one-time, 5 minutes) to connect the phone app or mobile browser
  - **Terminal**, **Files**, **Application Launcher** (rofi), Restart/Reconfigure Openbox
- **Desktop shortcuts** (`/home/astro/Desktop` → `/data/Desktop`): Firefox, OpenCode Web, OpenCode Terminal, OpenCode Mobile Pair, Files
- **tint2 panel** at the bottom shows open windows, clock and systray
- **Firefox ESR** starts maximized automatically (`wmctrl`) on the start page

## Defaults

- Resolution: `1280x720`, 24-bit color (`VNC_GEOMETRY`, `VNC_DEPTH` — keep 24-bit; 16-bit breaks page rendering)
- Port: `6080` (public noVNC), internal RFB `127.0.0.1:5901`, WebSocket `127.0.0.1:6081`, OpenCode `127.0.0.1:4096`
- User inside container: `astro` (uid 1000)
- Health check: `GET /healthz` (no auth) -> `200 ok`
- OpenCode version pinned by `ARG OPENCODE_VERSION=2.6.4`

## Environment

| Variable | Default | Meaning |
|---|---|---|
| `VNC_USER` | `admin` | Basic Auth username for noVNC |
| `VNC_PW` | generated & logged if unset | Basic Auth password (set this on CranL) |
| `VNC_GEOMETRY` | `1280x720` | Desktop resolution |
| `VNC_DEPTH` | `24` | VNC color depth (**must stay 24**) |
| `AUTOSTART_BROWSER` | `1` | Launch Firefox ESR on session start |
| `OPENCODE_SERVE` | `1` | Start the managed OpenCode service at boot |
| `OPENCODE_PORT` | `4096` | OpenCode service port (loopback only) |
| `OPENCODE_PASSWORD` | generated & stored in `/data/state/opencode_password` | OpenCode service password (user is always `opencode`) |
| `OPENCODE_MODEL` | unset | Optional default model (`provider/model`) passed to OpenCode |
| `OPENROUTER_API_KEY` | unset | OpenRouter provider key (auto-detected by OpenCode) |
| `OPENAI_API_KEY` | unset | OpenAI provider key |
| `ANTHROPIC_API_KEY` | unset | Anthropic provider key |
| `GEMINI_API_KEY` | unset | Google Gemini provider key |
| `TZ` | `Africa/Cairo` | Timezone |

## OpenCode

### Access

- **Web UI:** Firefox → `http://127.0.0.1:4096` (or desktop *OpenCode Web* shortcut). Click **Use password**, enter `OPENCODE_PASSWORD`, press Enter/Connect. OpenCode also ships a free built-in model (*Big Pickle Free*) so the chat is usable immediately; add a provider API key for other models.
- **Terminal UI:** Openbox menu → **OpenCode (Terminal)**, or `opencode` / `opencode --server http://127.0.0.1:4096` in any terminal.
- **Automation / CLI:** `opencode run "Explain this project"` inside `/home/astro/workspace`, `opencode service status`, `opencode pair`.
- **API check:** `curl -u opencode:$OPENCODE_PASSWORD http://127.0.0.1:4096/api/info`.

### Mobile / remote pairing (OpenCode v2.6.4)

Openbox menu → **OpenCode Mobile Pair (QR)** (or run `opencode pair --remote --yes` in a terminal). It enables the
end-to-end-encrypted OpenTunnel remote address and prints a public HTTPS pairing link plus QR code:
- Scan the QR with the OpenCode mobile app, **or** open the link in a mobile browser (OpenCode Web supports Safari/iOS 17.4+, Chrome/Android and Firefox).
- Links are one-time and expire after 5 minutes; run the shortcut again for a new link.
- Remote access requires the server password; `remoteAccepted: true` is stored in `/data/.config/opencode/service.json` so later links skip the prompt.

### Model provider

OpenCode auto-detects provider API keys from the container environment. Set one or more on the CranL app
(e.g. `OPENROUTER_API_KEY`, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`) and restart the app.
Optionally set `OPENCODE_MODEL` to pick a default model. You can also run `opencode auth login` inside the
desktop terminal; credentials are stored under `/data/.config/opencode`.

### Configuration

Global config is seeded once at `/data/.config/opencode/opencode.json` (persistent, survives deploys):

```json
{
  "$schema": "https://opencode.ai/config.json",
  "update": "disable",
  "formatter": true
}
```

OpenCode data (database, sessions, logs) lives under `/data/.local/share/opencode`, state under
`/data/.local/state`, and the managed service config in `/data/.config/opencode/service.json` — all on the
persistent volume.

## Stability, keyboard & clipboard

- **noVNC:** `/` redirects to `/vnc.html?autoconnect=1&resize=scale&reconnect=1&reconnect_delay=1000&quality=5&compression=2` — auto-reconnect every second after drops, client-side scaling (works on phones/tablets), balanced JPEG quality/compression.
- **WebSocket:** websockify runs with `--heartbeat=20` (pings clients so idle CDN/proxy connections stay alive and dead ones close cleanly); nginx has 7-day read/send/connect timeouts, `proxy_buffering off`, `proxy_request_buffering off`, `proxy_socket_keepalive on`, `tcp_nodelay on`.
- **Keyboard:** `setxkbmap -layout us,ara -option grp:alt_shift_toggle,grp_led:scroll` gives a complete XKB keymap (fixes missing/mismapped symbols); toggle Arabic/English with **Alt+Shift**; `xkb-data` installed. For shortcuts that the outer browser would intercept (Ctrl+W/Ctrl+T), use noVNC fullscreen or the in-desktop menu.
- **Clipboard:** `autocutsel -selection CLIPBOARD` bridges the noVNC clipboard with X applications so copy/paste works both ways.
- **Browser performance under VNC:** Firefox software WebRender with cosmetic animations/smooth scrolling disabled to reduce CPU and keep the VNC stream smooth.

## Persistent paths

`/data` is mounted as the CranL persistent volume and symlinked at boot:

- `/home/astro/.config` → `/data/.config` (Openbox, tint2, pcmanfm, OpenCode config, app configs)
- `/home/astro/.cache` → `/data/.cache`
- `/home/astro/.local` → `/data/.local` (local storage, OpenCode data & state)
- `/home/astro/.mozilla` → `/data/.mozilla` (Firefox profile, bookmarks, history, cookies, logins)
- `/home/astro/workspace` → `/data/workspace` (projects, persistent)
- `/home/astro/Downloads` → `/data/Downloads`
- `/home/astro/Desktop` → `/data/Desktop` (shortcuts, persistent)
- `/home/astro/Documents` → `/data/Documents`
- `/home/astro/Pictures` → `/data/Pictures`
- `/home/astro/.bash_history` → `/data/.bash_history`
- `/data/state` for misc persistent data (including `opencode_password` if generated)

## Image

GitHub Actions (`.github/workflows/docker-publish.yml`) builds, smoke-tests and pushes
`ghcr.io/roplizer3-tech/debian-lite-browser:latest` on every push to `main`.
