# The unpubd command

`unpubd` sets up and runs the registry on one machine: it writes the [Compose file](/deployment#compose-with-mongodb) and its settings into `~/.unpubd`, and drives Docker for you. It is a convenience. Everything it does can be done with `docker compose` directly.

## Install

You need the Dart SDK, Docker and the Docker Compose plugin.

```sh
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install
```

`install` asks a few questions, writes the files and pulls the images:

| Question | Meaning |
| --- | --- |
| Port on this machine | Where the registry is reachable. `4000` by default. |
| Public URL | What clients call the registry, `http://localhost:<port>` by default. With a [reverse proxy](/reverse-proxy), its `https://` address. |
| Who may read packages | `public`, or `authenticated` for a [private registry](/authentication#a-private-registry). |
| Email and password of the first administrator | Created when the registry first starts. |

Then start it:

```sh
unpubd up --detach
unpubd doctor
```

## Commands

| Command | What it does |
| --- | --- |
| `unpubd install` | Ask for the settings, write the files, pull the images. |
| `unpubd config` | Ask again and rewrite the files. Apply with `unpubd up --detach`. |
| `unpubd up [--detach]` | Start MongoDB and the registry. Without `--detach` it stays in the foreground, and Ctrl-C stops it. |
| `unpubd down` | Stop and remove the containers. The data stays in its volumes. |
| `unpubd pull` | Pull the newest images. Follow it with `unpubd up --detach`. |
| `unpubd doctor` | Show the settings, the containers and whether the registry is ready. |
| `unpubd admin ...` | Run [`unpub admin`](/authentication#managing-users) in the container: users and tokens. |
| `unpubd migrate ...` | Run `unpub migrate` in the container. |
| `unpubd reset` | **Delete** the containers and volumes, with every package and user. Asks first. |

```sh
unpubd admin create-token --email you@example.com --name laptop
unpubd admin create-user --email dev@example.com --role publisher
unpubd admin list-users
```

## `unpub` and `funpub`

Two shortcuts installed with it. They run `dart pub` and `flutter pub` with `PUB_HOSTED_URL` pointing at the local registry, so that a project resolves through it without changing your environment:

```sh
unpub get          # dart pub get, through the registry
funpub get         # flutter pub get, through the registry
```

## Files

| File | Contents |
| --- | --- |
| `~/.unpubd/unpubd.yaml` | Your answers, and the generated database password. |
| `~/.unpubd/docker-compose.yaml` | The Compose file. Rewritten by `install` and `config`. |
| `~/.unpubd/.env` | The variables for Compose and for the server. |

Set `UNPUBD_PATH` to keep them in another directory.

### More settings

`unpubd.yaml` has a few keys the questions do not cover:

| Key | Default | Meaning |
| --- | --- | --- |
| `image_tag` | `latest` | The tag of the unpubd image. |
| `mongo_tag` | `7` | The tag of the `mongo` image. |
| `unpub_host` | `0.0.0.0` | The address on this machine. `127.0.0.1` behind a reverse proxy on the same machine. |
| `mongo_database` | `unpubd` | The database name. |

Every other setting of the server goes into `~/.unpubd/.env` as a [`UNPUB_*` variable](/configuration). The command only rewrites the lines it manages and keeps yours:

```sh
echo 'UNPUB_UPSTREAM_MODE=proxy' >> ~/.unpubd/.env
unpubd up --detach
```

## Working with Compose directly

The directory is an ordinary Compose project named `unpubd`:

```sh
cd ~/.unpubd
docker compose ps
docker compose logs -f unpub
```

The volumes are `unpubd_mongodata` and `unpubd_packages`. The [backup](/operations#backup) commands apply as they are, with the database name `unpubd`.

## Coming from unpubd 0.2

See [Upgrading an installation made with the unpubd command](/upgrade#upgrading-an-installation-made-with-the-unpubd-command). `unpubd up` refuses to start while the container of 0.2 exists, because the package archives are inside it.
