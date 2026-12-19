FROM debian:trixie-slim

ARG OPENCODE_VERSION=2.6.4

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    LANGUAGE=en_US:en \
    HOME=/home/astro \
    DISPLAY=:1 \
    XDG_RUNTIME_DIR=/tmp/runtime-astro \
    LIBGL_ALWAYS_SOFTWARE=1 \
    MOZ_CRASHREPORTER_DISABLE=1 \
    GTK_THEME=Adwaita:dark \
    AUTOSTART_BROWSER=1 \
    VNC_GEOMETRY=1280x720 \
    VNC_DEPTH=24 \
    OPENCODE_SERVE=1 \
    OPENCODE_PORT=4096 \
    OPENCODE_SERVER_URL=http://127.0.0.1:4096 \
    TZ=Africa/Cairo

# Keep the image small: skip docs, man pages, groff and translations
RUN printf '%s\n' \
    'path-exclude /usr/share/doc/*' \
    'path-exclude /usr/share/man/*' \
    'path-exclude /usr/share/info/*' \
    'path-exclude /usr/share/lintian/*' \
    'path-exclude /usr/share/groff/*' \
    > /etc/dpkg/dpkg.cfg.d/01_nodoc

RUN apt-get update && apt-get install -y --no-install-recommends \
    tini ca-certificates openssl curl \
    tigervnc-standalone-server tigervnc-common tigervnc-tools \
    x11-xkb-utils x11-xserver-utils xauth xclip xkb-data \
    libxcb-cursor0 libxkbcommon-x11-0 libgl1 libegl1 \
    dbus dbus-x11 \
    novnc python3-websockify python3 \
    nginx-light \
    openbox tint2 pcmanfm feh xterm lxterminal rofi \
    adwaita-icon-theme autocutsel \
    firefox-esr \
    fonts-dejavu-core fonts-noto-core fonts-dejavu-mono \
    locales \
    procps iproute2 \
    git ripgrep less nano unzip openssh-client wmctrl \
    && sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/; s/^# *ar_EG.UTF-8 UTF-8/ar_EG.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# OpenCode CLI (pinned static Linux x64 binary; v2.6.4 supports OpenCode Web on
# mobile browsers and pairing/QR + OpenTunnel remote access to mobile apps)
RUN curl -fsSL "https://github.com/sst/opencode/releases/download/v${OPENCODE_VERSION}/opencode-linux-x64.tar.gz" \
        -o /tmp/opencode.tar.gz \
    && tar -xzf /tmp/opencode.tar.gz -C /usr/local/bin opencode \
    && chmod 755 /usr/local/bin/opencode \
    && rm -f /tmp/opencode.tar.gz \
    && /usr/local/bin/opencode --version

RUN useradd -m -u 1000 -s /bin/bash astro \
    && mkdir -p /opt/astro /data /var/log/nginx /run \
    && chown astro:astro /home/astro /data \
    && chown www-data:www-data /var/log/nginx \
    && printf '%s\n' \
        'export HISTFILE=/data/.bash_history' \
        'export TERM=xterm-256color' \
        'export OPENCODE_SERVER_URL=${OPENCODE_SERVER_URL:-http://127.0.0.1:4096}' \
        > /etc/profile.d/astro.sh \
    && chmod 644 /etc/profile.d/astro.sh \
    && git config --system --add safe.directory /data/workspace \
    && git config --system --add safe.directory '*' \
    && git config --system user.name "Astro" \
    && git config --system user.email "astro@localhost"

COPY config/nginx.conf /etc/nginx/nginx.conf
COPY config/openbox/ /opt/astro/openbox/
COPY config/tint2/ /opt/astro/tint2/
COPY config/pcmanfm/ /opt/astro/pcmanfm/
COPY config/desktop/ /opt/astro/desktop/
COPY config/firefox/user.js /opt/astro/firefox-user.js
COPY web/start.html /opt/astro/start.html
COPY web/wallpaper.png /opt/astro/wallpaper.png
COPY scripts/ /opt/astro/
RUN chmod +x /opt/astro/entrypoint.sh /opt/astro/session.sh /opt/astro/start-browser.sh \
        /opt/astro/opencode-tui.sh /opt/astro/opencode-pair.sh /opt/astro/desktop/*.desktop \
    && cp /opt/astro/desktop/*.desktop /usr/share/applications/

EXPOSE 6080
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD curl -fsS http://127.0.0.1:6080/healthz || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/opt/astro/entrypoint.sh"]
