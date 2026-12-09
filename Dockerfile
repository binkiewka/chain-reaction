FROM debian:bookworm-slim AS toolchain

SHELL ["/bin/bash", "-c"]
ARG GODOT_VERSION=4.7.2
ARG GODOT_LINUX_SHA512=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
ARG GODOT_TEMPLATES_SHA512=ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    wget \
    unzip \
    libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*

RUN set -euo pipefail; \
    BASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"; \
    wget -q "${BASE_URL}/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" -O /tmp/godot.zip; \
    echo "${GODOT_LINUX_SHA512}  /tmp/godot.zip" | sha512sum -c -; \
    unzip -q /tmp/godot.zip -d /tmp/godot_bin; \
    mv "/tmp/godot_bin/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot; \
    chmod +x /usr/local/bin/godot; \
    rm -rf /tmp/godot.zip /tmp/godot_bin; \
    wget -q "${BASE_URL}/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" -O /tmp/templates.tpz; \
    echo "${GODOT_TEMPLATES_SHA512}  /tmp/templates.tpz" | sha512sum -c -; \
    mkdir -p "/root/.local/share/godot/export_templates/${GODOT_VERSION}.stable"; \
    unzip -q -j /tmp/templates.tpz \
      "templates/web_nothreads_release.zip" \
      "templates/web_nothreads_debug.zip" \
      "templates/version.txt" \
      -d "/root/.local/share/godot/export_templates/${GODOT_VERSION}.stable"; \
    rm -f /tmp/templates.tpz

FROM toolchain AS build

ARG GODOT_VERSION=4.7.2
SHELL ["/bin/bash", "-c"]

WORKDIR /src
COPY game/ /src/game/
COPY scripts/test.sh /src/scripts/test.sh

RUN godot --headless --path /src/game --import --quit

RUN set -euo pipefail; \
    OUT="$(godot --headless --path /src/game --fixed-fps 60 --script res://tests/run_tests.gd 2>&1)"; \
    echo "${OUT}"; \
    if echo "${OUT}" | grep -qE '^(FAIL )|SCRIPT ERROR|Parse Error'; then exit 1; fi; \
    if ! echo "${OUT}" | grep -q 'ALL TESTS PASSED'; then exit 1; fi

RUN set -euo pipefail; \
    mkdir -p /out; \
    BUILD_ID="$(find /src/game -path /src/game/.godot -prune -o -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-10)"; \
    godot --headless --path /src/game --export-release "Web" "/out/workbench_${BUILD_ID}.html"; \
    cp "/out/workbench_${BUILD_ID}.html" /out/index.html; \
    printf '{"build":"%s","godot":"%s"}\n' "${BUILD_ID}" "${GODOT_VERSION}" > /out/version.json; \
    find /out -type f \( -name '*.wasm' -o -name '*.pck' -o -name '*.js' -o -name '*.html' \) -exec gzip -k -9 {} +

FROM scratch AS web-export
COPY --from=build /out /

FROM nginxinc/nginx-unprivileged:1.27-alpine AS runtime
COPY --from=build /out /usr/share/nginx/html
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1
EXPOSE 8080
