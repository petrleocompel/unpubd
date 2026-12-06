# unpubd

Your own Dart and Flutter package registry: a ready-made Docker image of
[unpub](https://github.com/petrleocompel/unpub), the self-hosted private Dart Pub
server, with a Compose file, a small installer and the documentation to run it.

**Documentation: <https://petrleocompel.github.io/unpubd/>** ([česky](https://petrleocompel.github.io/unpubd/cs/))

```
ghcr.io/petrleocompel/unpubd:latest
```

- unpub 3 with its web client, in a 30 MB image without a shell, for `linux/amd64` and `linux/arm64`, running as an unprivileged user
- user accounts with roles, personal API tokens for `dart pub` and CI, public or private reading
- pub.dev as an upstream: redirected to, or fetched, verified and kept
- health probes, Prometheus metrics, an audit log, webhooks, publishing policies, file or S3 storage

> **Coming from unpubd 0.2** (`ghcr.io/petrleocompel/unpubd:main`, `PRESHARED_*`
> tokens, Google Secret Manager)? Settings and authentication have changed. Read
> the [upgrade guide](https://petrleocompel.github.io/unpubd/upgrade) first: the
> old container holds your package archives.

## Quick start

You need Docker with the Compose plugin, 2.24 or later.

```sh
mkdir unpubd && cd unpubd
curl -fsSLO https://raw.githubusercontent.com/petrleocompel/unpubd/main/docker-compose.yaml

cat > .env <<'EOF'
MONGO_PASSWORD=replace-with-a-long-random-string
UNPUB_AUTH_ADMIN_EMAIL=you@example.com
UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters
UNPUB_SERVER_PUBLIC_URL=http://localhost:4000
EOF

docker compose up -d
curl http://localhost:4000/readyz
```

Open <http://localhost:4000> and log in. Then create a token and publish:

```sh
docker compose exec unpub /app/unpub admin create-token --email you@example.com --name laptop
dart pub token add http://localhost:4000
```

```yaml
# pubspec.yaml of the package
publish_to: http://localhost:4000
```

```sh
dart pub publish
```

and depend on it from another project:

```yaml
dependencies:
  my_package:
    hosted: http://localhost:4000
    version: ^1.0.0
```

The URL in `dart pub token add`, in `publish_to` and in `UNPUB_SERVER_PUBLIC_URL`
has to be the same one, and clients on other machines need HTTPS: see
[reverse proxy](https://petrleocompel.github.io/unpubd/reverse-proxy).

## Documentation

| | |
| --- | --- |
| [Quick start](https://petrleocompel.github.io/unpubd/quick-start) | A registry with MongoDB on one machine. |
| [Using the registry](https://petrleocompel.github.io/unpubd/usage) | Publishing, depending on packages, CI. |
| [Users and tokens](https://petrleocompel.github.io/unpubd/authentication) | Roles, personal tokens, a private registry. |
| [Docker image](https://petrleocompel.github.io/unpubd/docker-image) | Tags, layout, running it with `docker run`. |
| [Deployment](https://petrleocompel.github.io/unpubd/deployment) | Compose, an existing MongoDB, S3, Kubernetes. |
| [Reverse proxy](https://petrleocompel.github.io/unpubd/reverse-proxy) | Caddy, nginx, Traefik, Apache. |
| [Upstream proxy](https://petrleocompel.github.io/unpubd/upstream-proxy) | Redirecting to pub.dev or mirroring it. |
| [Configuration](https://petrleocompel.github.io/unpubd/configuration) | Every `UNPUB_*` variable. |
| [Operations](https://petrleocompel.github.io/unpubd/operations) | Health, logs, metrics, backup, webhooks. |
| [Upgrade guide](https://petrleocompel.github.io/unpubd/upgrade) | From unpubd 0.2 to 0.3. |
| [The unpubd command](https://petrleocompel.github.io/unpubd/cli) | The installer. |
| [Troubleshooting](https://petrleocompel.github.io/unpubd/troubleshooting) | |

## The unpubd command

An optional installer for a single machine. It writes the Compose file and its
settings into `~/.unpubd` and drives Docker for you.

```sh
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install
unpubd up --detach
unpubd doctor
```

| Command | |
| --- | --- |
| `unpubd install` | Ask for the settings, write the files, pull the images. |
| `unpubd config` | Ask again and rewrite the files. |
| `unpubd up [--detach]` | Start MongoDB and the registry. |
| `unpubd down` | Stop and remove the containers. The data stays. |
| `unpubd pull` | Pull the latest images. |
| `unpubd doctor` | Show the settings, the containers and whether the registry is ready. |
| `unpubd admin ...`, `unpubd migrate ...` | Run `unpub admin` and `unpub migrate` in the container. |
| `unpubd reset` | Delete the containers and the volumes, with every package and user. |

`unpub` and `funpub` come with it: they run `dart pub` and `flutter pub` with
`PUB_HOSTED_URL` pointing at the local registry.

## Development

```sh
dart pub get
dart format .
dart analyze
dart test

docker build -t unpubd:dev .          # the image, from the unpub commit pinned in pubspec.yaml
cd docs && npm ci && npm run dev      # the documentation site
```

The version of unpub in the image is the git `ref` of the `unpub` dependency in
`pubspec.yaml`, resolved in `pubspec.lock`. To move to a newer unpub, change the
`ref`, run `dart pub get`, and build.

`docker-compose.yaml` is embedded in the installer as `lib/src/compose_file.dart`.
A test fails when the two differ.

Pushing to `main` publishes the image as `latest`, `unpub-<version>` and
`sha-<commit>`, and the documentation to GitHub Pages. A `v1.2.3` tag also
publishes `1.2.3` and `1.2`.

## Credits

unpubd was started by [Brett Sutton](https://github.com/bsutton) at
[noojee/unpubd](https://github.com/noojee/unpubd). unpub was created by
[bytedance](https://github.com/bytedance/unpub). MIT licensed.
