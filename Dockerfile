#build bercon-cli via go
FROM golang:1-alpine AS bercon-cli_builder

ARG BERCON_VERSION="0.5.0"
ARG BERCON_TGZ_SHA256SUM=a6f8b078352d72644aee2a41dc1f47e05c6dbe15721b6583d60e1c89a318e3c8

WORKDIR /build

# install rcon
SHELL ["/bin/ash", "-o", "pipefail", "-c"]

ENV CGO_ENABLED=0
RUN wget -q https://github.com/WoozyMasta/bercon-cli/archive/refs/tags/v${BERCON_VERSION}.tar.gz -O bercon.tar.gz \
    && echo "${BERCON_TGZ_SHA256SUM}  bercon.tar.gz" | sha256sum -c - \
    && tar -xzvf bercon.tar.gz \
    && rm bercon.tar.gz \
    && mv bercon-cli-${BERCON_VERSION}/* ./ \
    && rm -rf bercon-cli-${BERCON_VERSION} \
    && go build -v ./cmd/bercon-cli

FROM debian:trixie-slim

LABEL maintainer="support@indifferentbroccoli.com" \
      name="indifferentbroccoli/dayz-server-docker" \
      github="https://github.com/indifferentbroccoli/dayz-server-docker" \
      dockerhub="https://hub.docker.com/r/indifferentbroccoli/dayz-server-docker"

ENV DEBIAN_FRONTEND=noninteractive

#upgrade for security patches
#apt-get ca-certs, curl, and procps
RUN dpkg --add-architecture i386 \
    && apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        procps \
        lib32gcc-s1 \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

#copy bercon from the build path.
COPY --from=bercon-cli_builder /build/bercon-cli /usr/bin/bercon-cli

COPY branding /branding

ENV SERVER_DIR=/dayz/server-files \
    WORKSHOP_DIR=/dayz/Steam \
    BACKUPS_DIR=/dayz/backups

#Create Steam user and install steamcmd for mod support
RUN useradd -m -u 1000 -s /bin/bash steam \
    && mkdir -p /opt/steamcmd /dayz \
    && curl -fsSL https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz \
        | tar -xz -C /opt/steamcmd \
    && chown -R steam:steam /opt/steamcmd /dayz \
    && chmod -R 755 /dayz

#copy scripts into the image
COPY --chown=steam:steam --chmod=755 ./scripts/*.sh /home/steam/server/

USER steam

WORKDIR /home/steam/server

HEALTHCHECK --start-period=5m \
    CMD pgrep "DayZServer" > /dev/null || exit 1

ENTRYPOINT ["/home/steam/server/init.sh"]