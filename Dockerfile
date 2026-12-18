FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    LANGUAGE=en_US:en \
    HOME=/home/astro \
    DISPLAY=:1 \
    XDG_RUNTIME_DIR=/tmp/runtime-astro \
    QT_QPA_PLATFORM=xcb \
    QT_X11_NO_MITSHM=1 \
    LIBGL_ALWAYS_SOFTWARE=1 \
    QTWEBENGINE_DISABLE_SANDBOX=1 \
    QTWEBENGINE_CHROMIUM_FLAGS="--no-sandbox --disable-gpu --disable-dev-shm-usage --disable-background-networking --disable-component-update --disable-sync --disable-translate --disable-features=TranslateUI,MediaRouter,OptimizationHints --renderer-process-limit=1 --num-raster-threads=1" \
    AUTOSTART_BROWSER=1 \
    VNC_GEOMETRY=1280x720 \
    VNC_DEPTH=16 \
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
    x11-xkb-utils x11-xserver-utils xauth xclip \
    libxcb-cursor0 libxkbcommon-x11-0 libgl1 libegl1 \
    dbus dbus-x11 \
    novnc python3-websockify python3 \
    nginx-light \
    icewm xterm pcmanfm feh \
    falkon \
    fonts-dejavu-core fonts-noto-core \
    locales \
    procps iproute2 \
    && sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/; s/^# *ar_EG.UTF-8 UTF-8/ar_EG.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

RUN useradd -m -u 1000 -s /bin/bash astro \
    && mkdir -p /opt/astro /data /var/log/nginx /run \
    && chown astro:astro /home/astro /data \
    && chown www-data:www-data /var/log/nginx

COPY config/nginx.conf /etc/nginx/nginx.conf
COPY config/icewm/ /opt/astro/icewm/
COPY web/start.html /opt/astro/start.html
COPY scripts/ /opt/astro/
RUN chmod +x /opt/astro/entrypoint.sh /opt/astro/session.sh /opt/astro/start-browser.sh

EXPOSE 6080
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD curl -fsS http://127.0.0.1:6080/healthz || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/opt/astro/entrypoint.sh"]
