# Astro Debian Lite — Remote Browser Desktop + OpenCode

Ultra-lightweight **Debian 13 (trixie)** cloud desktop for CranL apps:

- **Desktop:** IceWM (tiny window manager, low RAM)
- **Browser:** Firefox ESR (modern Gecko engine, persistent profile, renders all modern sites and OpenCode Web; replaced Falkon/QtWebEngine 6.8 which crashed on modern WASM apps)
- **Remote access:** TigerVNC + noVNC behind nginx with HTTP Basic Auth
- **OpenCode:** v2.6.4 CLI preinstalled (`/usr/local/bin/opencode`) with a local server (`opencode serve` on `127.0.0.1:4096`, password auth) and desktop shortcuts for **OpenCode (Terminal)** and **OpenCode Web**
- **Dev tools:** `git`, `ripgrep`, `curl`, `less`, `nano`, `openssh-client`, `wmctrl`, Python 3
- **Startup:** `tini` + shell entrypoint (no systemd bloat, no Docker-in-Docker)
- **Persistence:** whole `/data` volume keeps home config, Firefox profile, workspace and OpenCode config/sessions (named CranL volume or `create_docker_app volumes: ["/data"]`)

## Defaults

- Resolution: `1280x720`, 24-bit color (`VNC_GEOMETRY`, `VNC_DEPTH` — keep 24-bit; 16-bit breaks page rendering)
- Firefox ESR starts maximized automatically (`wmctrl`) so the browser fills the desktop while the IceWM taskbar stays visible
- A dark desktop wallpaper is applied at boot (`feh --bg-fill /opt/astro/wallpaper.png`)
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
| `OPENCODE_SERVE` | `1` | Start `opencode serve` on localhost at boot |
| `OPENCODE_PORT` | `4096` | OpenCode server port (loopback only) |
| `OPENCODE_PASSWORD` | generated & stored in `/data/state/opencode_password` | OpenCode server password (user is always `opencode`) |
| `OPENCODE_MODEL` | unset | Optional default model (`provider/model`) passed to OpenCode |
| `OPENROUTER_API_KEY` | unset | OpenRouter provider key (auto-detected by OpenCode) |
| `OPENAI_API_KEY` | unset | OpenAI provider key |
| `ANTHROPIC_API_KEY` | unset | Anthropic provider key |
| `GEMINI_API_KEY` | unset | Google Gemini provider key |
| `TZ` | `Africa/Cairo` | Timezone |

## OpenCode

### Access

- **Web UI:** inside Firefox open <http://127.0.0.1:4096> (or the "OpenCode Web" menu entry / start-page card). Click **Use password**, enter `OPENCODE_PASSWORD`, and press Enter/Connect. OpenCode also ships a free built-in model (*Big Pickle Free*) so the chat UI is usable immediately; add a provider API key for other models.
- **Terminal UI:** open the IceWM menu → **OpenCode (Terminal)** (runs `/opt/astro/opencode-tui.sh`, which connects to the running local server), or open xterm and run `opencode --server http://127.0.0.1:4096`.
- **Automation:** `opencode run "Explain this project"` inside `/home/astro/workspace`.
- **API check:** `curl -u opencode:$OPENCODE_PASSWORD http://127.0.0.1:4096/api/info`.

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

OpenCode data (database, sessions, logs) lives under `/data/.local/share/opencode` and state under
`/data/.local/state` — both on the persistent volume.

## Persistent paths

`/data` is mounted as the CranL persistent volume and symlinked at boot:

- `/home/astro/.config` → `/data/.config` (OpenCode config, app configs)
- `/home/astro/.cache` → `/data/.cache`
- `/home/astro/.local` → `/data/.local` (local storage, OpenCode data & state)
- `/home/astro/.mozilla` → `/data/.mozilla` (Firefox profile, bookmarks, history, cookies, logins)
- `/home/astro/.icewm` → `/data/.icewm`
- `/home/astro/workspace` → `/data/workspace` (projects, persistent)
- `/home/astro/Downloads` → `/data/Downloads`
- `/home/astro/Desktop` → `/data/Desktop`
- `/home/astro/Documents` → `/data/Documents`
- `/home/astro/Pictures` → `/data/Pictures`
- `/home/astro/.bash_history` → `/data/.bash_history`
- `/data/state` for misc persistent data (including `opencode_password` if generated)

## Image

GitHub Actions (`.github/workflows/docker-publish.yml`) builds, smoke-tests and pushes
`ghcr.io/roplizer3-tech/debian-lite-browser:latest` on every push to `main`.
