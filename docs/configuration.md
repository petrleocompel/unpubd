# Configuration reference

Every setting of the server, with its environment variable, its key in the configuration file and its default.

## How settings are read

From four places, each one overriding the one before:

1. the built-in defaults;
2. the configuration file: `unpub.yaml` in the working directory, which is `/app/unpub.yaml` in the image, or the file named with `serve --config <path>`;
3. environment variables;
4. the `--host` and `--port` flags of `serve`.

The server checks everything at startup and refuses to start with a list of every problem it found, so a typo in a value does not go unnoticed. Unknown `UNPUB_*` variables are ignored, because orchestrators add their own.

**Naming.** The variable of a key is `UNPUB_<SECTION>_<KEY>` in upper case, with an underscore between the words of a camelCase key: `server.publicUrl` is `UNPUB_SERVER_PUBLIC_URL`, `storage.s3.useSSL` is `UNPUB_STORAGE_S3_USE_SSL`.

**Values.**

| Kind | In the environment | In the file |
| --- | --- | --- |
| Boolean | `true` or `false` | `true` or `false` |
| List | separated by commas: `a,b,c` | a YAML list |
| Duration | a number and a unit: `30s`, `10m`, `12h`, `7d`, `2w`, `1y` | the same, as a string |
| Size | a number of bytes | the same |

An empty variable counts as not set.

Administrators can see the effective configuration, with secrets redacted and the source of each value, under **Admin → Settings**.

## Server {#server}

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_SERVER_HOST` | `server.host` | `0.0.0.0` | The address to listen on. Leave it alone in a container. |
| `UNPUB_SERVER_PORT` | `server.port` | `4000` | The port to listen on. In a container, change the published port instead. |
| `UNPUB_SERVER_PUBLIC_URL` | `server.publicUrl` | taken from each request | The address clients use, as an origin: `https://pub.example.com`, without a path. Used in the archive and upload URLs given to `dart pub`. Always set it behind a reverse proxy. `https` also marks the session cookie `Secure`. |
| `UNPUB_SERVER_TRUST_FORWARDED_FOR` | `server.trustForwardedFor` | `false` | Take the client address, for the login limit and the audit log, from the last entry of `X-Forwarded-For`. Only behind a [reverse proxy](/reverse-proxy) that sets it. |

## MongoDB {#mongo}

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_MONGO_URI` | `mongo.uri` | `mongodb://localhost:27017/dart_pub` | The connection string, including the database name. `mongodb://` and `mongodb+srv://`. Percent-encode special characters in the user name and password. MongoDB 3.6 or later. |

## Storage {#storage}

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_STORAGE_TYPE` | `storage.type` | `file` | `file` or `s3`. |
| `UNPUB_STORAGE_FILE_PATH` | `storage.file.path` | `/data/packages` in the image, `unpub-packages` otherwise | The directory for archives. |
| `UNPUB_STORAGE_S3_BUCKET` | `storage.s3.bucket` | | The bucket. Required for `s3`. |
| `UNPUB_STORAGE_S3_REGION` | `storage.s3.region` | `AWS_DEFAULT_REGION`, `AWS_REGION` | The region. Required for `s3`. |
| `UNPUB_STORAGE_S3_ENDPOINT` | `storage.s3.endpoint` | `AWS_S3_ENDPOINT`, else `s3.amazonaws.com` | The host name of the S3 service, without a scheme. |
| `UNPUB_STORAGE_S3_PORT` | `storage.s3.port` | | The port of the S3 service. |
| `UNPUB_STORAGE_S3_USE_SSL` | `storage.s3.useSSL` | `true` | Use HTTPS. |
| `UNPUB_STORAGE_S3_PATH_STYLE` | `storage.s3.pathStyle` | automatic | Force path-style addressing (`host/bucket` instead of `bucket.host`). MinIO usually needs `true`. |
| `UNPUB_STORAGE_S3_ACCESS_KEY` | `storage.s3.accessKey` | `AWS_ACCESS_KEY_ID` | The access key. |
| `UNPUB_STORAGE_S3_SECRET_KEY` | `storage.s3.secretKey` | `AWS_SECRET_ACCESS_KEY` | The secret key. |
| `UNPUB_STORAGE_S3_SESSION_TOKEN` | `storage.s3.sessionToken` | | The session token that goes with `accessKey`. Keys taken from the environment use `AWS_SESSION_TOKEN`. |

Without `storage.s3.accessKey`, the credentials come from `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`, or from the ECS task role (`AWS_CONTAINER_CREDENTIALS_RELATIVE_URI`). Credentials from different sources are never mixed. Examples are in [S3 storage](/deployment#s3-storage).

## Upstream {#upstream}

What happens to packages that are not hosted here. Explained in [Upstream proxy](/upstream-proxy). All but the first two only apply in `proxy` mode.

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_UPSTREAM_URL` | `upstream.url` | `https://pub.dev` | The upstream registry. |
| `UNPUB_UPSTREAM_MODE` | `upstream.mode` | `redirect` | `redirect` sends clients to the upstream, `proxy` fetches from it and keeps a copy. |
| `UNPUB_UPSTREAM_CACHE_TTL` | `upstream.cacheTtl` | `10m` | How long metadata is served without asking the upstream. `0` asks every time. Archives never expire. |
| `UNPUB_UPSTREAM_ALLOWLIST` | `upstream.allowlist` | any package | The only packages proxied. Others answer `404` and can be published here. |
| `UNPUB_UPSTREAM_TIMEOUT` | `upstream.timeout` | `30s` | How long the upstream may stay silent during a request, and how long a first download waits for a fetch slot. |
| `UNPUB_UPSTREAM_ALLOWED_ARCHIVE_HOSTS` | `upstream.allowedArchiveHosts` | none | Hosts besides that of `upstream.url` that archives and redirects may go to. Host names only. |
| `UNPUB_UPSTREAM_REQUIRE_SHA256` | `upstream.requireSha256` | `true` | Answer `502` for an archive the upstream gives no hash for. When `false`, it is served unverified, with a warning. |
| `UNPUB_UPSTREAM_MAX_ARCHIVE_BYTES` | `upstream.maxArchiveBytes` | `268435456` (256 MiB) | The largest archive fetched. |
| `UNPUB_UPSTREAM_MAX_CONCURRENT_FETCHES` | `upstream.maxConcurrentFetches` | `4` | How many archives are fetched at once. |
| `UNPUB_UPSTREAM_ALLOW_PUBLISH_WHEN_UNAVAILABLE` | `upstream.allowPublishWhenUnavailable` | `false` | Accept a new package name, with a warning, when the upstream cannot say whether it has it. |
| `UNPUB_UPSTREAM_ALLOW_PRIVATE_NETWORKS` | `upstream.allowPrivateNetworks` | `false` | Let the proxy fetch from loopback, link-local and private addresses. Needed for an internal mirror. |

## Publishing policies {#publish}

Rules every upload has to pass. A refused publish shows the reason in the output of `dart pub publish`, naming the setting.

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_PUBLISH_ALLOWED_NAME_PREFIXES` | `publish.allowedNamePrefixes` | any name | Package names must start with one of these, such as `acme_`. Applies to new versions of existing packages too. |
| `UNPUB_PUBLISH_MAX_ARCHIVE_BYTES` | `publish.maxArchiveBytes` | `104857600` (100 MiB) | The largest archive accepted. A reverse proxy needs the same limit. |
| `UNPUB_PUBLISH_MAX_UNPACKED_BYTES` | `publish.maxUnpackedBytes` | `536870912` (512 MiB) | The largest size an archive may unpack to. |
| `UNPUB_PUBLISH_REQUIRED_FILES` | `publish.requiredFiles` | none | Files the archive must have at its root, ignoring case, such as `README.md,CHANGELOG.md,LICENSE`. |
| `UNPUB_PUBLISH_REJECT_OLDER_THAN_LATEST` | `publish.rejectOlderThanLatest` | `false` | Refuse a version lower than the highest one that is not retracted. |
| `UNPUB_PUBLISH_REQUIRE_VERSION_BUMP` | `publish.requireVersionBump` | `true` | Refuse a version that already exists. When `false`, publishing it again replaces it, and clients that recorded its hash fail. |
| `UNPUB_PUBLISH_RETRACTION_WINDOW` | `publish.retractionWindow` | `7d` | How long after publishing someone who is not an administrator may retract a version. `0` is unlimited. |
| `UNPUB_PUBLISH_UPLOAD_TIMEOUT` | `publish.uploadTimeout` | `10m` | How long storing an uploaded archive may take. Must stay under 15 minutes. |

## Authentication {#auth}

Explained in [Users and tokens](/authentication).

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_AUTH_ADMIN_EMAIL` | `auth.admin.email` | | The first administrator, created when the server starts with no users. Set it together with the password. |
| `UNPUB_AUTH_ADMIN_PASSWORD` | `auth.admin.password` | | The password of that administrator, at least 8 characters. |
| `UNPUB_AUTH_READ_ACCESS` | `auth.readAccess` | `public` | `public`: anyone can read. `authenticated`: every route needs a token or a login, except the health probes and the login itself. |
| `UNPUB_AUTH_BOOTSTRAP_TOKEN` | `auth.bootstrapToken` | | Deprecated. A static token that acts as an administrator. |
| `UNPUB_AUTH_BOOTSTRAP_EMAIL` | `auth.bootstrapEmail` | `admin@localhost` | The email of the identity behind `auth.bootstrapToken`, recorded as the uploader of what it publishes. |
| `UNPUB_AUTH_READ_TOKENS` | `auth.readTokens` | | Deprecated. Static tokens that act as readers. |

## Audit log {#audit}

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_AUDIT_RETENTION_DAYS` | `audit.retentionDays` | `0` | How many days audit events are kept, at most 36500. `0` keeps them for good. |

## Webhooks {#webhooks}

The webhooks themselves are created in the web interface, see [Operations](/operations#webhooks).

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_WEBHOOKS_ENABLED` | `webhooks.enabled` | `true` | Queue and deliver webhook events. |
| `UNPUB_WEBHOOKS_TIMEOUT` | `webhooks.timeout` | `10s` | How long one delivery attempt may take, at most `5m`. |
| `UNPUB_WEBHOOKS_MAX_ATTEMPTS` | `webhooks.maxAttempts` | `5` | Attempts before a delivery is given up, 1 to 20. |
| `UNPUB_WEBHOOKS_ALLOW_HTTP` | `webhooks.allowHttp` | `false` | Accept plain `http` webhook URLs. |
| `UNPUB_WEBHOOKS_ALLOW_PRIVATE_NETWORKS` | `webhooks.allowPrivateNetworks` | `false` | Let webhooks reach loopback, link-local and private addresses, such as a CI server on the same network. |
| `UNPUB_WEBHOOKS_RETENTION_DAYS` | `webhooks.retentionDays` | `30` | How many days finished deliveries are kept, at most 36500. `0` keeps them. |

## Metrics {#metrics}

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_METRICS_ENABLED` | `metrics.enabled` | `true` | Serve Prometheus metrics on `/metrics`. |
| `UNPUB_METRICS_TOKEN` | `metrics.token` | | A Bearer token for the scraper. When set, `/metrics` needs it, or an administrator. |

## Web interface {#ui}

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_UI_MODE` | `ui.mode` | `spa` in the image | `spa`: the web client at `/` and the pages rendered by the server, which work without JavaScript, under `/classic`. `ssr`: those pages at `/` and the web client under `/app`. |
| `UNPUB_UI_ASSETS_DIR` | `ui.assetsDir` | `/app/ui` | The directory of the built web client. The image has it there already. |

## Logging {#logging}

| Variable | Key | Default | Description |
| --- | --- | --- | --- |
| `UNPUB_LOGGING_LEVEL` | `logging.level` | `info` | `debug`, `info`, `warning`, `error` or `off`. |
| `UNPUB_LOGGING_FORMAT` | `logging.format` | `text` | `text`, or `json` for a log collector. |

## Variables of the Compose file

These belong to [`docker-compose.yaml`](/deployment#compose-with-mongodb), not to the server. They are read from `.env`.

| Variable | Default | Description |
| --- | --- | --- |
| `MONGO_PASSWORD` | required | The password of the `root` user of the bundled MongoDB. |
| `MONGO_TAG` | `7` | The tag of the `mongo` image. |
| `UNPUBD_TAG` | `latest` | The tag of the unpubd image. |
| `HOST_PORT` | `4000` | The port on the host. |
| `HOST_ADDRESS` | `0.0.0.0` | The address on the host. |

## Other variables the server reads

| Variable | Description |
| --- | --- |
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | S3 credentials, when `storage.s3.accessKey` is not set. |
| `AWS_DEFAULT_REGION`, `AWS_REGION`, `AWS_S3_ENDPOINT` | Defaults for the S3 region and endpoint. |
| `AWS_CONTAINER_CREDENTIALS_RELATIVE_URI` | Set by ECS: the task role provides the credentials. |
| `TMPDIR` | Where proxied archives are spooled with S3 storage. `/tmp` by default. |

## Variables of unpubd 0.2 {#legacy}

Still understood by the image, translated at startup with a warning. Move to the new ones: the table is in the [upgrade guide](/upgrade#old-variables).

## A complete file

```yaml
server:
  publicUrl: https://pub.example.com
  trustForwardedFor: true

mongo:
  uri: mongodb://unpub:secret@mongo:27017/dart_pub?authSource=admin

storage:
  type: file
  file:
    path: /data/packages

upstream:
  mode: proxy
  allowlist: [http, path, collection]

publish:
  allowedNamePrefixes: [acme_]
  requiredFiles: [README.md, CHANGELOG.md, LICENSE]

auth:
  readAccess: authenticated

audit:
  retentionDays: 365

metrics:
  token: a-long-random-token

logging:
  level: info
  format: json
```

A commented example of every key is [`unpub.example.yaml`](https://github.com/petrleocompel/unpub/blob/master/unpub.example.yaml) in the unpub repository.
