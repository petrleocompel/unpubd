# Troubleshooting

Start with these three:

```sh
docker compose ps                      # is it running, is it healthy
docker compose logs --tail 100 unpub   # what does it say
curl -s http://localhost:4000/readyz   # what is not ready
```

## The server does not start

**It exits with a list of configuration problems.** The server checks every setting at startup and names each problem with the variable it came from. Fix them all: it does not start with a partly valid configuration.

**`failed to start` with a MongoDB error.** The server cannot reach or log in to MongoDB.

- Is the host in `UNPUB_MONGO_URI` reachable from the container? In Compose it is the service name, `mongo`, not `localhost`.
- A password with special characters has to be percent-encoded in the URI.
- With the bundled MongoDB, `MONGO_PASSWORD` only applies when the database is first created. If you changed it afterwards, change it back, or change the password in MongoDB.
- The database user is usually created in `admin`: the URI then needs `?authSource=admin`.

**`set MONGO_PASSWORD in .env`.** Compose says this itself: the `.env` file is missing next to `docker-compose.yaml`, or has no `MONGO_PASSWORD`.

**MongoDB does not start after changing `MONGO_TAG`.** MongoDB refuses data files from a release more than one major version back. Go back to the tag you had, and upgrade one release at a time.

## `/readyz` answers 503

The answer says which check failed.

**`storage` with `Permission denied`.** The server runs as user `65532` and cannot write to its data directory. This happens with host directories, and with volumes that an earlier image filled as root:

```sh
docker run --rm -v unpubd_packages:/data alpine chown -R 65532:65532 /data
```

**`mongo`.** The connection to MongoDB was lost. The server does not reconnect: restart it once MongoDB is back.

## Publishing fails

**`Missing Bearer token`, or `dart pub` keeps asking for authentication.** The token is stored for another URL than the one being called. The URL of `dart pub token add`, `publish_to` in the pubspec and `UNPUB_SERVER_PUBLIC_URL` have to be identical, including the scheme, the port and `localhost` versus `127.0.0.1`. Check what the server believes:

```sh
curl -s http://localhost:4000/webapi/config
dart pub token list
```

**It works on `localhost` but not from other machines.** Dart only sends tokens over HTTPS. Put a [reverse proxy with TLS](/reverse-proxy) in front and set `UNPUB_SERVER_PUBLIC_URL` to the `https://` address.

**`403`.** The token is valid but not allowed to do this:

- it has only the `read` scope;
- the user is a `reader`;
- the user is not among the uploaders of the package. An administrator can add them under **Admin → Packages**.

**`413`, or the upload breaks off.** The archive is larger than the reverse proxy allows (`client_max_body_size` in nginx) or than `UNPUB_PUBLISH_MAX_ARCHIVE_BYTES`, 100 MiB by default.

**A policy refuses it.** The message of `dart pub publish` names the setting: a name prefix, a required file, a version that exists. See [publishing policies](/configuration#publish).

**`upstream registry unavailable, cannot verify that <name> is free`.** In proxy mode a new package name is checked against the upstream, which could not be reached. Try again, or see [Names cannot collide](/upstream-proxy#names-cannot-collide).

## `dart pub get` fails

**`401`.** The registry is private and the client has no token for it: `dart pub token add <url>`. In CI, check that the variable given with `--env-var` is set in that step.

**Archive URLs point to the wrong host**, such as `http://localhost:4000` or an internal name. `UNPUB_SERVER_PUBLIC_URL` is not set to the address clients use.

**`502` for packages from pub.dev.** In proxy mode the server could not fetch from the upstream. It needs direct outbound HTTPS and does not use `HTTP_PROXY`. See [Network access](/upstream-proxy#network-access).

**The hash of an archive does not match.** A version was deleted and published again with other contents, or `publish.requireVersionBump` is off and it was replaced. Clients that locked the old hash have to update their lockfile.

## Logging in

**`429` on the login page.** Ten failed attempts within 15 minutes for that email or address. Wait, or, when everyone is locked out at once, set `UNPUB_SERVER_TRUST_FORWARDED_FOR=true` behind your reverse proxy: without it every user has the address of the proxy.

**The administrator from `.env` cannot log in.** `UNPUB_AUTH_ADMIN_EMAIL` and `UNPUB_AUTH_ADMIN_PASSWORD` are only used when the server starts with no users. If users exist already, for example after a migration, set a password from the command line:

```sh
docker compose exec unpub /app/unpub admin list-users
docker compose exec unpub /app/unpub admin set-password --email you@example.com
```

**Locked out completely.** `unpub admin` needs no login:

```sh
docker compose exec unpub /app/unpub admin create-user --email you@example.com --role admin
docker compose exec unpub /app/unpub admin set-password --email you@example.com
```

**The session is lost right after logging in.** `UNPUB_SERVER_PUBLIC_URL` is `https://...` but the site is opened over plain `http`: the session cookie is then marked `Secure` and the browser does not send it back.

## The web interface

**A blank page, or styles and scripts are missing.** A reverse proxy is changing the pages or their `Content-Security-Policy` header. Pass both through untouched. The pages rendered by the server, which need no JavaScript, are at `/classic`.

**The registry has to live under a path, like `/pub/`.** That is not supported: it needs a host name of its own.

## After upgrading from unpubd 0.2

**Lines starting with `unpubd:` in the log.** The image found variables of 0.2 and translated them. They are reminders, not errors. See [what the image does for you](/upgrade#old-variables).

**The packages are listed but downloads answer 404.** The archives were inside the old container and did not come along. Restore them from the copy you made, into `/data/packages`, then run `unpub migrate --rerun 0002`.

**Tokens stopped working.** Tokens from Google Secret Manager are no longer read, and of several `PRESHARED_UPLOAD_TOKENS` only the first still publishes. Create [personal tokens](/authentication#personal-tokens).

**Everyone can read the registry.** You moved to the new variables without `UNPUB_AUTH_READ_ACCESS=authenticated`.

## Getting help

When you report a problem, include the output of these, with the secrets removed:

```sh
docker compose exec unpub /app/unpub version
docker compose ps
docker compose logs --tail 200 unpub
curl -s http://localhost:4000/readyz
```

and the `X-Request-Id` of a failing request, which finds its line in the log. Issues: [github.com/petrleocompel/unpubd](https://github.com/petrleocompel/unpubd/issues).
