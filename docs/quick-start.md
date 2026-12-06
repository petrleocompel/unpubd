# Quick start

A registry with MongoDB on one machine, in five minutes. You need Docker with the Compose plugin (`docker compose version` answers 2.24 or later).

## 1. Get the Compose file

```sh
mkdir unpubd && cd unpubd
curl -fsSLO https://raw.githubusercontent.com/petrleocompel/unpubd/main/docker-compose.yaml
```

<<< @/../docker-compose.yaml

## 2. Write the settings

Next to it, create a file named `.env`:

```sh
MONGO_PASSWORD=replace-with-a-long-random-string
UNPUB_AUTH_ADMIN_EMAIL=you@example.com
UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters
UNPUB_SERVER_PUBLIC_URL=http://localhost:4000
```

`openssl rand -hex 24` makes a good password. Then keep the file to yourself: `chmod 600 .env`.

| Variable | What it is |
| --- | --- |
| `MONGO_PASSWORD` | The password of the `root` user of the bundled MongoDB. It is set when the database is first created, so do not change it afterwards. Letters and digits only: it becomes part of a URL. |
| `UNPUB_AUTH_ADMIN_EMAIL`, `UNPUB_AUTH_ADMIN_PASSWORD` | The first administrator, created when the server starts with no users. At least 8 characters. Ignored once any user exists. |
| `UNPUB_SERVER_PUBLIC_URL` | The address clients use, without a path. The server puts it into the download and upload URLs it hands to `dart pub`, so it has to be the address your clients really use. |

The Compose file also reads `HOST_PORT` (4000), `HOST_ADDRESS` (`0.0.0.0`), `UNPUBD_TAG` (`latest`) and `MONGO_TAG` (`7`). Every other `UNPUB_*` variable you put into `.env` reaches the server: see the [configuration reference](/configuration).

## 3. Start it

```sh
docker compose up -d
docker compose ps        # both services become "healthy"
curl http://localhost:4000/readyz
```

```json
{"status":"ok","checks":{"mongo":{"status":"ok"},"storage":{"status":"ok"}}}
```

Open <http://localhost:4000> and log in with the administrator from `.env`.

## 4. Create a token and publish

`dart pub` authenticates with a personal token. Create one in the web interface under **Account**, or from the command line:

```sh
docker compose exec unpub /app/unpub admin create-token \
  --email you@example.com --name laptop
```

The secret is printed once. Give it to the Dart client:

```sh
dart pub token add http://localhost:4000
```

Point a package at the registry in its `pubspec.yaml` and publish it:

```yaml
publish_to: http://localhost:4000
```

```sh
dart pub publish
```

::: warning The URL has to match
`dart pub` sends a token only to the exact URL it was added for. Use the same URL in `dart pub token add`, in `publish_to` and in `UNPUB_SERVER_PUBLIC_URL`: `http://localhost:4000` and `http://127.0.0.1:4000` are two different servers to it.
:::

## 5. Depend on it

```yaml
dependencies:
  my_package:
    hosted: http://localhost:4000
    version: ^1.0.0
```

## Where to go from here

- Clients other than this machine need HTTPS: put a [reverse proxy](/reverse-proxy) in front. Dart only sends tokens over HTTPS, `localhost` excepted.
- Make it [private](/authentication#a-private-registry), so that reading needs a token too.
- Keep copies of what you depend on from pub.dev with the [upstream proxy](/upstream-proxy).
- Set up a [backup](/operations#backup) before you rely on it.
