# OpenTAKServer image for the home node (arm64 or amd64). SPDX-License-Identifier: GPL-2.0-or-later
FROM python:3.12-slim
ARG OTS_VERSION=
RUN addgroup --gid 1024 ots && \
    adduser --home /app --disabled-password --gecos "" --force-badname --uid 1024 --gid 1024 ots && \
    apt-get update && apt-get install -y --no-install-recommends curl git ffmpeg libpq-dev gcc libc6-dev && \
    rm -rf /var/lib/apt/lists/*
COPY --chmod=0755 entrypoint.sh /entrypoint.sh
USER ots
WORKDIR /app
RUN python3 -m venv /app/venv
ENV PATH="/app/venv/bin:$PATH"
RUN pip install --no-cache-dir "opentakserver${OTS_VERSION:+==$OTS_VERSION}" "psycopg[binary]"
EXPOSE 8081 8087 8089
ENTRYPOINT ["/entrypoint.sh"]
STOPSIGNAL SIGINT
