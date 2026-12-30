FROM python:3.12-slim
ARG VERSION=4.5.1
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 libasound2t64 && rm -rf /var/lib/apt/lists/* \
 && curl -fLsS --retry 3 https://github.com/godotengine/godot-builds/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_linux.x86_64.zip -o /tmp/g.zip \
 && unzip -q /tmp/g.zip -d /tmp && install -m755 /tmp/Godot*_linux.x86_64 /usr/local/bin/godot && rm /tmp/g.zip /tmp/Godot* \
 && pip install --no-cache-dir websockets==16.0 "cryptography>=45,<51" && useradd -m game && mkdir /state && chown game /state
WORKDIR /game
COPY project.godot .
COPY scripts scripts
RUN rm -rf scripts/gm scripts/ui/gm_catalog.gd
COPY data data
COPY server server
USER game
ENV BIND=0.0.0.0 GAME_DB=/state/realm.sqlite
ENTRYPOINT ["python","-u","server/gateway.py"]
