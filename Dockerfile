# Build stage: export the Godot project to Web (HTML5)
FROM debian:bookworm-slim AS build
ARG GODOT_VERSION=4.6.3
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates wget unzip fontconfig \
    && rm -rf /var/lib/apt/lists/*
RUN wget -q https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip \
    && unzip -q Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip \
    && mv Godot_v${GODOT_VERSION}-stable_linux.x86_64 /usr/local/bin/godot \
    && rm Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip \
    && wget -q https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz \
    && mkdir -p /root/.local/share/godot/export_templates/${GODOT_VERSION}.stable \
    && unzip -q -j Godot_v${GODOT_VERSION}-stable_export_templates.tpz 'templates/web_nothreads_*' 'templates/version.txt' \
       -d /root/.local/share/godot/export_templates/${GODOT_VERSION}.stable \
    && rm Godot_v${GODOT_VERSION}-stable_export_templates.tpz
WORKDIR /src
COPY . .
RUN mkdir -p build/web \
    && godot --headless --path . --import || true
RUN godot --headless --path . --export-release "Web" build/web/index.html \
    && test -f build/web/index.html

# Runtime stage: serve static files on $PORT (Railway)
FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=build /src/build/web /srv
ENV PORT=8080
EXPOSE 8080
CMD ["caddy", "run", "--config", "/etc/caddy/Caddyfile", "--adapter", "caddyfile"]
