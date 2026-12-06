# 0.3.0

Moves to unpub 3 (3.0.0-dev.7). **Breaking**: settings and authentication have
changed. Follow the [upgrade guide](https://petrleocompel.github.io/unpubd/upgrade)
before pulling the new image over a 0.2 deployment.

## Server and image

- unpub 3: user accounts with roles, personal API tokens, a new web client with
  an administration, public or authenticated reading, pub.dev as an upstream
  (redirect or proxy), file or S3 storage, webhooks, an audit log, Prometheus
  metrics, `/healthz` and `/readyz`.
- Settings are `UNPUB_*` environment variables or an `unpub.yaml` file.
- The image is built from scratch: no shell, about 30 MB, `linux/amd64` and
  `linux/arm64`, with a Docker health check and a signed build provenance.
- **Breaking**: the server runs as user `65532`, not root. Data it writes to must
  belong to that user.
- **Breaking**: package archives are stored in `/data/packages`, a volume. 0.2
  kept them in `/unpub/packages` inside the container: copy them out before the
  old container is removed.
- **Breaking**: the port inside the container is always `4000`.
- **Breaking**: Google Secret Manager tokens, Google sign-in and
  `/api/secretmanager/refresh` are removed.
- **Breaking**: `TZ` has no effect, times are in UTC.
- The variables of 0.2 (`MONGO_ROOT_*`, `MONGO_HOST`, `MONGO_PORT`, `UNPUBD_PORT`,
  `UNPUBD_HOST`, `PRESHARED_*`) are still read and translated at start, with a
  warning, and keep the registry private. Only the first of
  `PRESHARED_UPLOAD_TOKENS` keeps publishing.
- Image tags are now `latest`, `unpub-<version>`, `sha-<commit>` and releases.
  The `main` tag stays the last 0.2 image and is no longer updated.

## The unpubd command

- Rewritten around `docker compose`: `install`, `config`, `up`, `down`, `pull`,
  `doctor`, `reset`.
- New `unpubd admin ...` and `unpubd migrate ...`, which run in the container.
- `unpubd run` is removed.
- Recognises a 0.2 installation and keeps its database password, database,
  MongoDB release and privacy. `unpubd up` refuses to replace the 0.2 container
  until told to, because it holds the package archives.
- Your own lines in `~/.unpubd/.env` are kept when the file is rewritten.
- `funpub` runs only `flutter pub`. It used to run `dart pub` first.

## Project

- Documentation site in English and Czech at
  <https://petrleocompel.github.io/unpubd/>, published by CI.
- A reference `docker-compose.yaml` in the root of the repository.
- CI for formatting, analysis and tests. `pubspec.lock` is committed, so the
  image is built from a pinned unpub.
- Dart SDK 3.5 or later.

# 0.2.0

- upgraded to dart 3
- google secret manager support to store the tokens

# 0.1.0

- preshared token and email support (no Oauth needed), can be used as private repository

# 0.0.8
Improved doco on how to use.

# 0.0.7
- updated the desription and added a repository.

# 0.0.6
 - first beta.
