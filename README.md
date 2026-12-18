# Astro Debian Lite — Remote Browser Desktop

Ultra-lightweight **Debian 13 (trixie)** cloud desktop for CranL apps:

- **Desktop:** IceWM (tiny window manager, low RAM)
- **Browser:** Falkon (Qt WebEngine / Chromium engine, persistent profile)
- **Remote access:** TigerVNC + noVNC behind nginx with HTTP Basic Auth
- **Startup:** `tini` + shell entrypoint (no systemd bloat, no Docker-in-Docker)
- **Persistence:** whole home/config/downloads/browser profile stored on the `/data` volume (`create_docker_app volumes: ["/data"]`)

## Defaults

- Resolution: `1280x720`, 16-bit color (`VNC_GEOMETRY`, `VNC_DEPTH`)
- Port: `6080` (public noVNC), internal RFB `127.0.0.1:5901`, WebSocket `127.0.0.1:6081`
- User inside container: `astro` (uid 1000)
- Health check: `GET /healthz` (no auth) -> `200 ok`

## Environment

| Variable | Default | Meaning |
|---|---|---|
| `VNC_USER` | `admin` | Basic Auth username |
| `VNC_PW` | generated & logged if unset | Basic Auth password (set this on CranL) |
| `VNC_GEOMETRY` | `1280x720` | Desktop resolution |
| `VNC_DEPTH` | `16` | VNC color depth (16 = faster) |
| `AUTOSTART_BROWSER` | `1` | Launch Falkon on session start |
| `TZ` | `Africa/Cairo` | Timezone |

## Persistent paths

`/data` is mounted as the CranL persistent volume and symlinked at boot:

- `/home/astro/.config` → `/data/.config` (Falkon profile, bookmarks, history, passwords)
- `/home/astro/.cache` → `/data/.cache`
- `/home/astro/.local` → `/data/.local` (local storage, cookies)
- `/home/astro/.icewm` → `/data/.icewm`
- `/home/astro/Downloads` → `/data/Downloads`
- `/home/astro/Desktop` → `/data/Desktop`
- `/home/astro/Documents` → `/data/Documents`
- `/home/astro/Pictures` → `/data/Pictures`
- `/data/state` for misc persistent data

## Access

Open `https://<app>.cranl.net/` and log in with `VNC_USER` / `VNC_PW`;
noVNC auto-connects (`autoconnect=1&resize=scale&reconnect=1`).

## Image

GitHub Actions builds and pushes `ghcr.io/roplizer3-tech/debian-lite-browser:latest`.
