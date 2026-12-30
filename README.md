# My custom Caddy image

[Caddy](https://caddyserver.com) with the
[Cloudflare DNS module](https://github.com/caddy-dns/cloudflare), based on the
official Alpine image. It runs as a non-root user (UID and GID 1000).

This repository was largely created by AI for testing purposes.

## Usage

```yaml
services:
  caddy:
    image: ghcr.io/christianfahrner/caddy:alpine-cloudflare
    restart: unless-stopped
    read_only: true
    cap_drop: [ALL]
    cap_add: [NET_BIND_SERVICE]
    security_opt: ["no-new-privileges:true"]
    ports:
      - "80:80"
      - "443:443"
      - "443:443/udp"
    environment:
      CF_API_TOKEN: ${CF_API_TOKEN:?}
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile:ro
      - caddy_data:/data
      - caddy_config:/config

volumes:
  caddy_data:
  caddy_config:
```

`NET_BIND_SERVICE` is required: without it the container does not start.

## Moving from an image that ran as root

Older images ran as root, so existing certificates belong to root. Stop Caddy
and back up its volumes, then change the owner once. Use your own volume names
from `docker volume ls`:

```bash
docker run --rm --user 0 -v caddy_data:/data -v caddy_config:/config --entrypoint chown ghcr.io/christianfahrner/caddy:alpine-cloudflare -R 1000:1000 /data /config
```

UID 1000 must also be able to read your Caddyfile and any files it serves. To
postpone the move, set `user: "0:0"` in your compose file.

## Verifying the image

Images are signed with [cosign](https://github.com/sigstore/cosign) (v3 or
later):

```bash
cosign verify --certificate-identity https://github.com/ChristianFahrner/caddy/.github/workflows/docker-publish.yml@refs/heads/main --certificate-oidc-issuer https://token.actions.githubusercontent.com ghcr.io/christianfahrner/caddy:alpine-cloudflare
```

## Updates

A daily workflow looks for new versions of the official Caddy images and
releases of the Cloudflare module. If there are any, it builds, tests, publishes
and signs a new image without manual steps. `.build-inputs` records what the
last published image was built from. A failed build is retried the next day.

Dependabot opens pull requests for the actions that the workflow uses.

## Testing locally

```bash
docker build --pull --no-cache -t caddy:test . && ./test/smoke.sh caddy:test
```
