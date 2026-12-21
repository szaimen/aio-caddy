FROM caddy:2.11.9-builder-alpine AS builder

ENV CADDY_MAXMIND_VERSION=v1.0.3
# v0.1.3 is the latest tag, but its quic matcher is broken after the hybrid
# refactor (mholt/caddy-l4#499). PR #485 (layer4 as packet conn wrapper for
# UDP, so STUN/TURN and HTTP/3 can share udp/443) is merged on master but
# not tagged yet, so pin the master pseudo-version until v0.1.4+ is released.
ENV CADDY_L4_VERSION=v0.1.4-0.20261203100202-83261eddca6a
ENV CADDY_DESEC_DNS_VERSION=v1.1.0

WORKDIR /usr/bin

RUN set -ex; \
    xcaddy build --with github.com/porech/caddy-maxmind-geolocation@"$CADDY_MAXMIND_VERSION" \
        --with github.com/mholt/caddy-l4@"$CADDY_L4_VERSION" \
        --with github.com/caddy-dns/desec@"$CADDY_DESEC_DNS_VERSION"; \
    /usr/bin/caddy list-modules

FROM alpine:3.25.0

# hadolint ignore=DL3018
RUN set -ex; \
    apk upgrade --no-cache -a; \
    apk add --no-cache shadow; \
    groupdel www-data; \
    addgroup -g 33 -S www-data; \
    adduser -u 33 -D -S -G www-data www-data; \
    apk del shadow; \
    apk add --no-cache tzdata bash bind-tools netcat-openbsd util-linux-misc; \
    mkdir -p /data/caddy; \
    chown 33:33 -R /data; \
    chmod 770 -R /data

VOLUME /data

COPY --from=builder /usr/bin/caddy /usr/local/bin/caddy
COPY --chmod=775 start.sh /start.sh
COPY --chown=33:33 Caddyfile /Caddyfile

# hadolint ignore=DL3066
USER www-data
ENTRYPOINT [ "/start.sh" ]

# Needed for Nextcloud AIO so that image cleanup can work. 
# Unfortunately, this needs to be set in the Dockerfile in order to work.
LABEL org.label-schema.vendor="Nextcloud"
