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

The token has no effect until your `Caddyfile` uses it. This example gets all
certificates through the Cloudflare DNS challenge:

```caddyfile
{
	acme_dns cloudflare {env.CF_API_TOKEN}
}

example.com {
	respond "Hello"
}
```

## Moving from an image that ran as root

Older images ran as root, so existing certificates belong to root. Stop Caddy
and back up its volumes, then change the owner once. Use your own volume names
from `docker volume ls`:

```bash
docker run --rm --user 0 -v caddy_data:/data -v caddy_config:/config --entrypoint chown ghcr.io/christianfahrner/caddy:alpine-cloudflare -R 1000:1000 /data /config
```

If you mount host directories as `/data` and `/config` instead of named volumes,
UID 1000 must be able to write to them as well. Change their owner on the host:
`sudo chown -R 1000:1000 <data directory> <config directory>`.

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
releases of the Cloudflare module. If there are any, it builds, tests, signs and
publishes a new image without manual steps. `.build-inputs` records what the
last published image was built from.

Merging to `main` publishes only if the `Dockerfile`, `.dockerignore` or the
publish workflow changed, or if a new version is available. To publish anyway,
start the workflow by hand. The next daily run retries failed updates.

Dependabot opens pull requests for the actions that the workflow uses.

## Testing locally

```bash
docker build --pull --no-cache -t caddy:test . && ./test/smoke.sh caddy:test
```
