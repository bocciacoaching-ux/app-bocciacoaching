FROM debian:bookworm as builder

WORKDIR /app

# Install dependencies
RUN apt-get update && apt-get install -y \
    git \
    curl \
    unzip \
    xz-utils \
    && rm -rf /var/lib/apt/lists/*

# Flutter estable sin historial (--depth 1): el clon completo pesa ~1 GB y
# solo se descarga cuando Render no tiene esta capa en caché.
RUN git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /flutter

ENV PATH="/flutter/bin:$PATH"
ENV FLUTTER_SKIP_DOWNLOAD_LOCK_FILE=true

# Prevent tar from trying to preserve ownership (fails in rootless/BuildKit envs)
ENV TAR_OPTIONS="--no-same-owner"

# Mark flutter dir as safe for git (running as root)
RUN git config --global --add safe.directory /flutter

# Configure Flutter for web only
RUN /flutter/bin/flutter config --enable-web --no-analytics && \
    /flutter/bin/flutter config --no-enable-android && \
    /flutter/bin/flutter config --no-enable-ios && \
    /flutter/bin/flutter config --no-enable-linux-desktop && \
    /flutter/bin/flutter config --no-enable-macos-desktop && \
    /flutter/bin/flutter config --no-enable-windows-desktop

# Pre-download Dart SDK without Gradle
RUN /flutter/bin/dart --version

# Precache only the web artifacts to avoid downloading Android/Gradle wrapper
RUN /flutter/bin/flutter precache --web --no-android --no-ios --no-linux --no-macos --no-windows --no-fuchsia

# Dependencias en su propia capa: solo se vuelven a bajar si cambia pubspec.
# packages/ tiene el paquete local de íconos (Material Symbols Rounded), que
# pubspec usa por ruta: tiene que estar antes del pub get.
COPY pubspec.yaml pubspec.lock ./
COPY packages ./packages
RUN /flutter/bin/flutter pub get --no-example

COPY . .

# BUILD_ID identifica el despliegue: la app lo compara con build_id.txt para
# avisar que hay una versión nueva; cache_bust.sh pone hash a los .js.
# --no-wasm-dry-run: sin esto Flutter compila además una versión WebAssembly
# de prueba (que no se publica) en paralelo con la de JavaScript; duplica el
# trabajo y la memoria del paso más largo.
# --no-pub: las dependencias ya se resolvieron en la capa anterior.
# Sin --no-tree-shake-icons: la fuente de íconos (Material Symbols Rounded)
# se recorta a los que usa la app (~1 MB en vez de ~15 MB).
RUN BUILD_ID=$(date +%Y%m%d%H%M%S) && \
    /flutter/bin/flutter build web --release --no-pub --no-wasm-dry-run \
      --dart-define=BUILD_ID=$BUILD_ID && \
    sh tool/web/cache_bust.sh build/web $BUILD_ID

FROM nginx:alpine
COPY --from=builder /app/build/web /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY security_headers.conf /etc/nginx/snippets/security_headers.conf

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
