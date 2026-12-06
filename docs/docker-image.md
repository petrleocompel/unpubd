# Docker image

```
ghcr.io/petrleocompel/unpubd
```

The image holds unpub, its web client, and the certificates and libraries the program needs. Nothing else: no shell, no package manager.

## Tags

| Tag | What it is |
| --- | --- |
| `latest` | The current state of the `main` branch. |
| `unpub-3.0.0-dev.7` | The latest image built from that version of unpub. |
| `sha-<commit>` | One exact build. It never changes. |
| `1.2.3`, `1.2` | A release of unpubd, published when a `v1.2.3` tag is pushed. |

For production, pin a tag that does not move (`sha-<commit>` or a release) and upgrade on purpose: `latest` follows development.

::: warning The `main` tag
`ghcr.io/petrleocompel/unpubd:main` is the last image of unpubd 0.2. It is no longer updated, so that deployments which pull it automatically are not switched to a version with other settings. Moving on from it is described in the [upgrade guide](/upgrade).
:::

Images are built for `linux/amd64` and `linux/arm64`, and each carries a signed build provenance you can check with `gh attestation verify oci://ghcr.io/petrleocompel/unpubd:latest --owner petrleocompel`.

## What is inside

| | |
| --- | --- |
| Program | `/app/unpub` |
| Default command | `/app/unpub serve` |
| Working directory | `/app` |
| Web client | `/app/ui` |
| Data | `/data`, declared as a volume. Packages are stored in `/data/packages`. |
| Port | `4000` |
| User | `65532:65532`, not root |
| Health check | `/app/unpub healthcheck`, every 30 seconds |
| Preset variable | `UNPUB_STORAGE_FILE_PATH=/data/packages` |

The time zone database is not included, so `TZ` has no effect: log timestamps and the days of the download statistics are in UTC.

## Running it

The server needs a MongoDB (3.6 or later) and somewhere to keep the archives.

```sh
docker run -d --name unpub \
  -p 4000:4000 \
  -v unpub-data:/data \
  -e UNPUB_MONGO_URI=mongodb://user:password@mongo.example.com:27017/dart_pub?authSource=admin \
  -e UNPUB_SERVER_PUBLIC_URL=https://pub.example.com \
  -e UNPUB_AUTH_ADMIN_EMAIL=you@example.com \
  -e UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters \
  ghcr.io/petrleocompel/unpubd:latest
```

All settings are `UNPUB_*` environment variables, listed in the [configuration reference](/configuration). A configuration file works too: mount it as `/app/unpub.yaml`, where both `serve` and the health check find it.

```sh
docker run -d --name unpub -p 4000:4000 -v unpub-data:/data \
  -v ./unpub.yaml:/app/unpub.yaml:ro \
  ghcr.io/petrleocompel/unpubd:latest
```

## Volumes and permissions

Mount a volume at `/data`, or at `/data/packages`. Without one, Docker creates an anonymous volume, and the packages are gone when the container is removed.

The server runs as user `65532`. A new named volume gets the right owner by itself. A host directory, or a volume that another image filled, has to be writable by that user:

```sh
sudo chown -R 65532:65532 /srv/unpub/packages

# or, for a named volume
docker run --rm -v unpub-data:/data alpine chown -R 65532:65532 /data
```

When it is not, the server starts but `/readyz` answers `503` with `Permission denied`, and publishing fails.

With [S3 storage](/deployment#s3-storage) nothing is kept in `/data`, and the container needs no volume.

## Commands

The image runs the command line of unpub. Anything after the image name replaces `serve`:

```sh
docker run --rm ghcr.io/petrleocompel/unpubd:latest version
docker run --rm ghcr.io/petrleocompel/unpubd:latest --help
```

In a running container, with the same settings as the server:

```sh
docker exec unpub /app/unpub admin list-users
docker exec unpub /app/unpub admin create-token --email you@example.com --name laptop
docker exec unpub /app/unpub migrate --dry-run
docker exec unpub /app/unpub healthcheck && echo ready
```

| Command | What it does |
| --- | --- |
| `serve [--config path] [--host address] [--port number]` | Start the server. |
| `admin ...` | Manage users and tokens, see [Users and tokens](/authentication#managing-users). |
| `migrate [--dry-run] [--rerun step]` | Apply data migrations, see the [upgrade guide](/upgrade). |
| `healthcheck [--config path] [--port number]` | Ask the server in this container for `/readyz`. Exit code 0 when it is ready. |
| `version` | Print the version of unpub. |

There is no shell in the image, so `docker exec -it unpub sh` does not work. To look at the data, mount the volume into another image: `docker run --rm -it -v unpub-data:/data alpine sh`.

## Health

The image declares a health check, so `docker ps` shows `healthy` once MongoDB answers and the storage accepts writes, and Compose can wait for it with `depends_on: {unpub: {condition: service_healthy}}`.

Orchestrators that probe over HTTP use the endpoints directly:

| Endpoint | Answers |
| --- | --- |
| `GET /healthz` | `200` while the process runs. Use it as the liveness probe. |
| `GET /readyz` | `200` when MongoDB and the storage work, `503` with the details otherwise. Use it as the readiness probe. |

Both stay open on a private registry.

## Hardening

The image works with a read-only root filesystem, without capabilities and without privilege escalation. It writes to `/data` and, with S3 storage in proxy mode, to `/tmp`:

```yaml
services:
  unpub:
    image: ghcr.io/petrleocompel/unpubd:latest
    read_only: true
    tmpfs: [/tmp]
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    volumes:
      - packages:/data/packages
```

## Variables of unpubd 0.2

The image still understands the variables of the previous image (`MONGO_HOST`, `PRESHARED_UPLOAD_TOKENS` and the others). It translates them at startup, prints a warning for each, and keeps such a registry private. They are listed in the [upgrade guide](/upgrade#old-variables).

## Building it yourself

```sh
git clone https://github.com/petrleocompel/unpubd.git && cd unpubd
docker build -t unpubd .
```

The server and the web client both come from the commit of unpub pinned in `pubspec.yaml`. To build another one, change `ref` there and run `dart pub get` to update `pubspec.lock`. `docker buildx build --platform linux/amd64,linux/arm64 .` builds both architectures on one machine without emulation.
