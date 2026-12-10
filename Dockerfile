# Build stage: export the Godot project to HTML5 (Web)
FROM debian:bookworm-slim AS build
ARG GODOT_VERSION=4.6
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates wget unzip libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/godot
RUN wget -q https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip \
    && unzip -q Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip \
    && mv Godot_v${GODOT_VERSION}-stable_linux.x86_64 /usr/local/bin/godot \
    && wget -q https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz \
    && mkdir -p /root/.local/share/godot/export_templates/${GODOT_VERSION}.stable \
    && unzip -q Godot_v${GODOT_VERSION}-stable_export_templates.tpz \
    && mv templates/web_* /root/.local/share/godot/export_templates/${GODOT_VERSION}.stable/ \
    && rm -rf /opt/godot/*
WORKDIR /app
COPY . .
RUN mkdir -p build/web \
    && godot --headless --import || true
RUN godot --headless --export-release "Web" build/web/index.html \
    && test -f build/web/index.html

# Runtime stage: serve static files with nginx on $PORT (Railway)
FROM nginx:alpine
COPY --from=build /app/build/web /usr/share/nginx/html
COPY nginx.conf.template /etc/nginx/templates/default.conf.template
COPY docker/16-calima-server.envsh /docker-entrypoint.d/16-calima-server.envsh
RUN chmod +x /docker-entrypoint.d/16-calima-server.envsh
# Resolver DNS del contenedor para el proxy hacia el servidor (NGINX_LOCAL_RESOLVERS)
ENV NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1
ENV PORT=8080
# URL de la API del servidor (destino del proxy /api, /health y /socket.io), p. ej. https://calima-online-server-production.up.railway.app/api
ENV API_URL=""
# URL del cliente web (para el enlace al Manual del menú), p. ej. https://calima-web.up.railway.app
ENV WEB_URL=""
EXPOSE 8080
