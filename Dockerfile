# The publish workflow overrides these with exact digests and a release tag.
ARG BUILDER_IMAGE=caddy:builder-alpine
ARG RUNTIME_IMAGE=caddy:alpine

FROM ${BUILDER_IMAGE} AS builder

# Part of the RUN command, so a new plugin release invalidates the build cache.
ARG CLOUDFLARE_VERSION=latest
RUN xcaddy build --with "github.com/caddy-dns/cloudflare@${CLOUDFLARE_VERSION}"

FROM ${RUNTIME_IMAGE}

COPY --from=builder /usr/bin/caddy /usr/bin/caddy
