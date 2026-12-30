# All versions are pinned here and in go.mod. Dependabot proposes updates.
FROM golang:1.27.5-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS source
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download && go mod verify
COPY main.go ./

# Lists known vulnerabilities in the code that ships, using the same Go
# version. Fails only if a fixed version exists.
# Run with: docker build --no-cache --progress plain --target vulncheck .
FROM source AS vulncheck
RUN apk add --no-cache jq
COPY test/vulncheck.sh /usr/local/bin/
RUN go tool govulncheck -format json . > /tmp/report.json && vulncheck.sh /tmp/report.json

FROM source AS builder
RUN apk add --no-cache libcap-setcap
RUN CGO_ENABLED=0 go build -trimpath -ldflags='-s -w' -o /caddy . \
	&& setcap cap_net_bind_service=+ep /caddy

FROM caddy:2.11.9-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0
COPY --from=builder /caddy /usr/bin/caddy
USER 1000:1000
