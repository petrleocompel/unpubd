# Upgrade guide

From **unpubd 0.2** (unpub 2, the image `ghcr.io/petrleocompel/unpubd:main`) to **unpubd 0.3** (unpub 3.0.0-dev.7, the image `ghcr.io/petrleocompel/unpubd:latest`).

Your packages, versions and download counts stay. What changes is how the server is configured and how people authenticate.

::: danger Read this first: the package archives
unpubd 0.2 stored the package archives **inside the container**, in `/unpub/packages`, unless you mounted a volume there yourself. Removing or recreating that container deletes them, and `docker compose up` recreates a container whenever its image changes.

Copy them out **before anything else**, as [step 2](#_2-save-the-archives) shows.
:::

## What changed

| | unpubd 0.2 | unpubd 0.3 |
| --- | --- | --- |
| Server | unpub 2 with preshared tokens | unpub 3: users, roles, personal tokens, a new web interface with administration |
| Settings | `MONGO_*`, `UNPUBD_PORT`, `PRESHARED_*`, `GOOGLE_*` | `UNPUB_*`, or a `unpub.yaml` file |
| Reading | always needs a token | public by default, private with `UNPUB_AUTH_READ_ACCESS=authenticated` |
| Tokens | lists in the environment or in Google Secret Manager | personal tokens of users, created in the web interface or with `unpub admin` |
| Google Secret Manager, Google sign-in | supported | **removed** |
| Archives | `/unpub/packages` in the container | `/data/packages`, a volume |
| User in the container | root | `65532`, not root |
| Port in the container | `UNPUBD_PORT` | always `4000` |
| Image tag | `main` | `latest`, `sha-<commit>`, releases. `main` stays the last 0.2 image and is no longer updated. |
| Time zone | `TZ` | always UTC |

Also new, and worth knowing before you upgrade:

- Package names must match `[a-z_][a-z0-9_]*` with at most 64 characters. A stored package with another name is no longer reachable.
- A package without an `uploaders` list can only be changed by an administrator.
- The endpoint `/api/secretmanager/refresh` is gone.

## What the image does for you {#old-variables}

The new image still reads the variables of 0.2, so that an existing deployment starts. Each one is translated at startup, with a warning in the log:

| Variable of 0.2 | Becomes | Notes |
| --- | --- | --- |
| `MONGO_ROOT_USERNAME`, `MONGO_ROOT_PASSWORD`, `MONGO_HOST`, `MONGO_PORT` | `UNPUB_MONGO_URI` | As `mongodb://<user>:<password>@<host>:<port>/unpubd?authSource=admin`. The database is `unpubd`, the one 0.2 always used. |
| `MONGO_DATABASE` | nothing | 0.2 ignored it too. |
| `UNPUBD_PORT` | `UNPUB_SERVER_PORT` | |
| `UNPUBD_HOST` | `UNPUB_SERVER_HOST` | |
| `PRESHARED_UPLOAD_TOKENS` | `UNPUB_AUTH_BOOTSTRAP_TOKEN` | **Only the first token.** It acts as an administrator. The others stop working for publishing. |
| `PRESHARED_UPLOAD_EMAIL` | `UNPUB_AUTH_BOOTSTRAP_EMAIL` | |
| `PRESHARED_ALLOWED_TOKENS` | `UNPUB_AUTH_READ_TOKENS` | All of them, as readers. |
| `GOOGLE_SECRET_NAME`, `GOOGLE_SECRET_REFRESH_TOKEN`, `GOOGLE_SERVICE_ACCOUNT_JSON_BASE64` | nothing | Ignored, with a warning. Tokens kept in Google Secret Manager **stop working**. |
| `TZ` | nothing | |

When any of the old variables is present and `UNPUB_AUTH_READ_ACCESS` is not set, the image sets it to `authenticated`: a registry that was private stays private.

A setting given through its new `UNPUB_*` variable always wins over the old one.

This is a bridge to get you running, not a place to stay. The static tokens it maps to are themselves deprecated, so finish with [step 8](#_8-move-to-the-new-settings).

## Upgrading a Compose deployment

The steps below were tested against a registry created with unpubd 0.2 on MongoDB 5.0. The service is called `unpubd` and the database service `mongodb`, as in the Compose file of the old README: adjust the names to yours.

### 1. Back up the database

```sh
docker compose exec -T mongodb sh -c \
  'mongodump --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db unpubd --archive --gzip' \
  > unpubd-0.2-db.archive.gz
```

Also note the image you are running, to be able to go back:

```sh
docker inspect --format '{{index .RepoDigests 0}}' ghcr.io/petrleocompel/unpubd:main
```

### 2. Save the archives

Stop the server, without removing it, and copy the archives out:

```sh
docker compose stop unpubd
docker cp "$(docker compose ps -aq unpubd)":/unpub/packages ./packages
ls packages | head          # <name>-<version>.tar.gz
sudo chown -R 65532:65532 ./packages
```

The `chown` is needed because the new server does not run as root. If you had a volume mounted at `/unpub/packages`, keep it, give it the same owner and mount it at `/data/packages` in the next step.

### 3. Collect the tokens

If your tokens were in Google Secret Manager, export the secret now: the new server cannot read it. You need the read tokens, and the upload tokens with their email addresses.

### 4. Change the Compose file

In the `unpubd` service:

```yaml
  unpubd:
    image: ghcr.io/petrleocompel/unpubd:latest   # [!code ++]
    restart: unless-stopped
    depends_on:
      - mongodb
    environment:
      MONGO_ROOT_USERNAME: ${MONGO_ROOT_USERNAME}
      MONGO_ROOT_PASSWORD: ${MONGO_ROOT_PASSWORD}
      MONGO_HOST: ${MONGO_HOST:-mongodb}
      MONGO_PORT: ${MONGO_PORT:-27017}
      UNPUBD_PORT: ${UNPUBD_PORT:-4000}
      GOOGLE_SECRET_NAME: ${GOOGLE_SECRET_NAME}                                   # [!code --]
      GOOGLE_SECRET_REFRESH_TOKEN: ${GOOGLE_SECRET_REFRESH_TOKEN}                 # [!code --]
      GOOGLE_SERVICE_ACCOUNT_JSON_BASE64: ${GOOGLE_SERVICE_ACCOUNT_JSON_BASE64}   # [!code --]
      PRESHARED_ALLOWED_TOKENS: ${PRESHARED_ALLOWED_TOKENS}
      PRESHARED_UPLOAD_EMAIL: ${PRESHARED_UPLOAD_EMAIL}
      PRESHARED_UPLOAD_TOKENS: ${PRESHARED_UPLOAD_TOKENS}
      UNPUB_SERVER_PUBLIC_URL: https://pub.example.com   # [!code ++]
    volumes:                                             # [!code ++]
      - ./packages:/data/packages                        # [!code ++]
    ports:
      - ${UNPUBD_PORT:-4000}:${UNPUBD_PORT:-4000}
```

- Leave the `mongodb` service exactly as it is, **including its image tag**. MongoDB cannot skip major releases, and unpub 3 works with every MongoDB from 3.6 on.
- If the tokens came from Google Secret Manager, put them into `.env` for now, so that clients keep working: the read tokens in `PRESHARED_ALLOWED_TOKENS`, separated by commas, and **one** upload token in `PRESHARED_UPLOAD_TOKENS` with its email in `PRESHARED_UPLOAD_EMAIL`. The upload token no longer has to be in the read list as well.
- Tokens may only contain the characters `a-z A-Z 0-9 . _ ~ + / = -`. With any other character the server refuses to start and says so.

### 5. Start the new server

```sh
docker compose up -d unpubd
docker compose logs unpubd
```

```
unpubd: MONGO_ROOT_USERNAME, MONGO_ROOT_PASSWORD, MONGO_HOST and MONGO_PORT: deprecated, use UNPUB_MONGO_URI
unpubd: PRESHARED_ALLOWED_TOKENS: deprecated, use UNPUB_AUTH_READ_TOKENS
unpubd: UNPUB_AUTH_READ_ACCESS is not set: keeping the registry private (authenticated), as unpubd 0.2 was. ...
INFO unpub.mongo connected to MongoDB version=5.0.13
WARNING unpub.accounts there are no users, set auth.admin.email and auth.admin.password or run unpub admin create-user
INFO unpub.cli listening host=0.0.0.0 port=4000 readAccess=authenticated
```

Check that it is ready. If the storage check fails with `Permission denied`, the `chown` of step 2 is missing.

```sh
curl -s http://localhost:4000/readyz
```

### 6. Migrate the data

The migration creates a user for every email that uploaded a package, and records the SHA-256 of every archive, which current `dart pub` clients expect. Look first, then apply:

```sh
docker compose exec unpubd /app/unpub migrate --dry-run
docker compose exec unpubd /app/unpub migrate
```

```
0001_users_from_uploaders: applied
  create placeholder user info@example.com with role admin
0002_version_sha256: applied
  hash my_package@1.2.3
```

An archive that is missing from `/data/packages` is skipped with a warning, and that version keeps being listed without a hash. Put the file in place and run `migrate --rerun 0002`.

The users it creates are placeholders: they own their packages but cannot log in until they get a password.

### 7. Create your administrator

```sh
docker compose exec unpubd /app/unpub admin create-user \
  --email you@example.com --role admin
docker compose exec unpubd /app/unpub admin set-password --email you@example.com
docker compose exec unpubd /app/unpub admin list-users
```

Log in to the web interface. Your packages are there, and under **Admin → Users** you can give the placeholder users a password or a role.

At this point the registry works as before: the old read tokens read, the first upload token publishes.

### 8. Move to the new settings

Now replace what the bridge translates.

**Tokens.** For every person and every CI job, create a personal token, and hand it over:

```sh
docker compose exec unpubd /app/unpub admin create-user --email ci@example.com --role reader
docker compose exec unpubd /app/unpub admin create-token \
  --email ci@example.com --name ci --scopes read --expires-in 1y
```

Clients replace the old token with `dart pub token add <url>`. People who publish need the role `publisher`, and to be an uploader of their packages, which the migration already arranged for whoever published them before.

**Variables.** When nobody uses the old tokens any more, switch the service to the new variables:

```yaml
  unpubd:
    image: ghcr.io/petrleocompel/unpubd:latest
    restart: unless-stopped
    depends_on:
      - mongodb
    environment:
      UNPUB_MONGO_URI: mongodb://${MONGO_ROOT_USERNAME}:${MONGO_ROOT_PASSWORD}@mongodb:27017/unpubd?authSource=admin
      UNPUB_SERVER_PUBLIC_URL: https://pub.example.com
      UNPUB_AUTH_READ_ACCESS: authenticated
    volumes:
      - ./packages:/data/packages
    ports:
      - ${UNPUBD_PORT:-4000}:4000
```

Three things to get right:

- **`UNPUB_AUTH_READ_ACCESS: authenticated`.** Without the old variables nothing keeps the registry private for you. Leave this out only if you want it readable by everyone.
- **The database name `unpubd`** in the URI. That is where your data is.
- **The port.** The server now listens on `4000` in the container, so the mapping is `<host port>:4000`.

Start it again and check that the log has no line starting with `unpubd:` and no warning about `auth.bootstrapToken` or `auth.readTokens`.

Then continue with what is new: a [reverse proxy](/reverse-proxy) with `UNPUB_SERVER_TRUST_FORWARDED_FOR`, a [backup](/operations#backup), and perhaps the [upstream proxy](/upstream-proxy).

## Upgrading an installation made with the `unpubd` command

The command keeps its settings in `~/.unpubd`. The new version recognises an installation of 0.2 and keeps its database password, its database, its MongoDB release (5.0.13) and its privacy.

```sh
# 1. Back up the database and save the archives, while the old containers exist.
docker exec mongo sh -c \
  'mongodump --username root --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db unpubd --archive --gzip' \
  > unpubd-0.2-db.archive.gz
docker stop unpubd
docker cp unpubd:/unpub/packages ./unpubd-packages

# 2. Install the new command and let it rewrite its files.
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install

# 3. Start. The command refuses while the old container exists, so that the
#    archives cannot be lost by accident. You saved them in step 1.
unpubd up --detach --discard-old-container

# 4. Put the archives into the new volume.
docker run --rm -v unpubd_packages:/data -v "$PWD/unpubd-packages":/old:ro alpine \
  sh -c 'cp -a /old/. /data/ && chown -R 65532:65532 /data'

# 5. Create your administrator and migrate.
unpubd admin create-user --email you@example.com --role admin
unpubd admin set-password --email you@example.com
unpubd migrate --dry-run
unpubd migrate
```

`unpubd install` asks for the first administrator, so step 5 only needs `create-user` if you skipped that. Preshared tokens you had added to `~/.unpubd/unpubd.yaml` by hand are carried over and translated as [described above](#old-variables).

## Going back

The new server adds collections and fields and leaves the existing documents readable by 0.2, but packages published after the upgrade are stored in a layout 0.2 does not know. To go back, restore the backup of step 1 and the archives of step 2 with the image digest you noted, rather than only switching the image.

## Checklist

- [ ] Database backed up, old image digest noted
- [ ] Archives copied out of the old container and owned by `65532`
- [ ] Tokens exported from Google Secret Manager, if they were there
- [ ] MongoDB image tag unchanged
- [ ] `/readyz` answers `ok`
- [ ] `migrate` applied, no archive reported missing
- [ ] An administrator with a password exists
- [ ] A client can `dart pub get` and `dart pub publish`
- [ ] Personal tokens handed out, old variables removed
- [ ] `UNPUB_AUTH_READ_ACCESS` set on purpose
