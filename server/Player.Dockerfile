# Isolated preview host. Keep the engine and template versions identical.
FROM python:3.12-slim AS base
ARG VERSION=4.5.1
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 libasound2t64 && rm -rf /var/lib/apt/lists/* \
 && curl -fLsS --retry 3 https://github.com/godotengine/godot-builds/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_linux.x86_64.zip -o /tmp/g.zip \
 && unzip -q /tmp/g.zip -d /tmp && install -m755 /tmp/Godot*_linux.x86_64 /usr/local/bin/godot && rm /tmp/g.zip /tmp/Godot* \
 && pip install --no-cache-dir websockets==16.0 "cryptography>=45,<51" && useradd -m game && mkdir /state && chown game /state
FROM base AS export
WORKDIR /src
COPY project.godot export_presets.cfg ./
COPY assets assets
COPY scenes scenes
COPY loot loot
COPY data data
COPY scripts scripts
COPY tools/player_project.py tools/
ARG PLAYER_MODE=--disposable
RUN python tools/player_project.py /client ${PLAYER_MODE} && mkdir /web && mkdir -p /root/.local/share/godot/export_templates/${VERSION}.stable \
 && curl -fLsS --retry 3 https://github.com/godotengine/godot-builds/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_export_templates.tpz -o /tmp/export.tpz \
 && unzip -qj /tmp/export.tpz 'templates/web*release.zip' -d /root/.local/share/godot/export_templates/${VERSION}.stable && rm /tmp/export.tpz \
 && godot --headless --path /client --editor --import \
 && godot --headless --path /client --export-release Web /web/index.html \
 && test -s /web/index.wasm && test -s /web/index.pck
FROM base
WORKDIR /game
COPY --from=export /web /web
COPY --from=export /client/scripts scripts
COPY --from=export /client/data data
COPY project.godot .
# Only the public, checked test build identity. No operator files in the player.
ARG DEX_BUILD_JSON
RUN if [ -n "$DEX_BUILD_JSON" ]; then printf '%s' "$DEX_BUILD_JSON" > studio-build.json; fi
COPY server/realm.gd server/gateway.py server/web.py server/studio.py server/
USER game
ENV BIND=0.0.0.0 GAME_DB=/state/preview.sqlite PLAYER_WEB=/web
ENTRYPOINT ["python","-u","server/gateway.py"]
