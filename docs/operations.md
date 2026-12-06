# Operations and backup

## Health

| Endpoint | Answers |
| --- | --- |
| `GET /healthz` | `200` while the process runs. |
| `GET /readyz` | `200` when MongoDB answers and the storage accepts a write. Otherwise `503` with the failing check. |

```sh
curl -s https://pub.example.com/readyz
```

```json
{"status":"ok","checks":{"mongo":{"status":"ok"},"storage":{"status":"ok"}}}
```

The image runs the same check as its Docker health check, so `docker ps` shows `healthy` or `unhealthy`.

::: warning After losing MongoDB
The server does not reconnect once its MongoDB connection is lost. `/readyz` then answers `503` until the process is restarted. Docker does not restart an unhealthy container on its own: restart it (`docker compose restart unpub`), or use an orchestrator that acts on the probe.
:::

## Logs

The server writes to standard output: one line per request, with the method, path, status, duration and request ID, and its own messages.

```sh
docker compose logs -f unpub
```

```sh
UNPUB_LOGGING_FORMAT=json     # for a log collector
UNPUB_LOGGING_LEVEL=debug     # when looking for a problem
```

Every answer has an `X-Request-Id` header, and an error page or a JSON error with a `5xx` status shows the same ID. Ask the person who reports a problem for it, and find the line with the stack trace:

```sh
docker compose logs unpub | grep 4f6c0d2e9a...
```

Passwords, token secrets and the credentials in the MongoDB URI never appear in the logs.

## Starting and stopping

On `SIGTERM`, which is what `docker stop` and `docker compose down` send, the server stops accepting connections, finishes the requests in flight for up to 30 seconds and closes MongoDB. Docker waits 10 seconds by default before it kills a container. To let long uploads finish:

```yaml
services:
  unpub:
    stop_grace_period: 35s
```

## Metrics

`GET /metrics` answers in the Prometheus text format: requests by route, method and status, request durations, downloads, publishes, upstream fetches, webhook deliveries, the number of packages and versions, the size of the storage and whether MongoDB answers.

Who may read it:

| | Without `metrics.token` | With `metrics.token` |
| --- | --- | --- |
| Public registry | anyone | the token, or an administrator |
| Private registry | an administrator | the token, or an administrator |

```sh
UNPUB_METRICS_TOKEN=a-long-random-token
```

```yaml
# prometheus.yml
scrape_configs:
  - job_name: unpub
    scheme: https
    metrics_path: /metrics
    authorization:
      type: Bearer
      credentials_file: /etc/prometheus/unpub-metrics-token
    static_configs:
      - targets: ['pub.example.com']
```

The token opens nothing but `/metrics`. `UNPUB_METRICS_ENABLED=false` removes the endpoint. Useful alerts: `unpub_mongo_up == 0`, a rising rate of `unpub_http_requests_total{status=~"5.."}`, and `unpub_webhook_deliveries_total{result="failed"}`.

## Backup

Back up MongoDB and the package store together, **MongoDB first**. An archive without its database record is only left over and gets cleaned up, but a record without its archive is a version nobody can download.

### What to keep

| Collection | Back up | Why |
| --- | --- | --- |
| `packages` | yes | Versions, pubspecs, READMEs, uploaders. |
| `users`, `tokens` | yes | Accounts and token hashes. |
| `stats`, `version_stats` | yes | Download counts. |
| `webhooks` | yes | Webhooks with their secrets: protect the dump. |
| `audit` | if you need the trail | |
| `migrations` | yes | Which migrations ran. |
| `admin_set`, `webhook_deliveries` | optional | Rebuilt, or only a delivery log. |
| `upstream_cache`, `upstream_archives` | no | Fetched again from the upstream. |
| `sessions`, `upload_reservations`, `object_locks` | no | Short-lived. |

In the package store, leave out `.unpub-tmp/`, and `upstream/` if you do not keep proxied archives.

### With the Compose file

```sh
# 1. The database, as one compressed file.
docker compose exec -T mongo sh -c \
  'mongodump --username root --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db dart_pub --archive --gzip' \
  > unpub-db-$(date +%F).archive.gz

# 2. The packages.
docker run --rm -v unpubd_packages:/data:ro -v "$PWD":/backup alpine \
  tar czf /backup/unpub-packages-$(date +%F).tar.gz --exclude .unpub-tmp -C /data .
```

An installation made with the `unpubd` command uses the database `unpubd` instead of `dart_pub`.

With S3 storage, turn on versioning or replication for the bucket, or copy it: `aws s3 sync s3://my-packages backup/ --exclude '.unpub-tmp/*' --exclude '.unpub/*'`.

### Restore

Stop the server, restore the **packages first**, then the database, then start:

```sh
docker compose stop unpub

docker run --rm -v unpubd_packages:/data -v "$PWD":/backup alpine \
  sh -c 'tar xzf /backup/unpub-packages-2026-12-01.tar.gz -C /data && chown -R 65532:65532 /data'

docker compose exec -T mongo sh -c \
  'mongorestore --username root --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --drop --archive --gzip' \
  < unpub-db-2026-12-01.archive.gz

docker compose start unpub
docker compose exec unpub /app/unpub migrate --dry-run   # should plan 0 changes
```

The server recreates its indexes when it starts. Test a restore once, before you need it.

## Webhooks

Webhooks tell another system, such as CI or a chat, that a package changed. Administrators create them under **Admin → Webhooks**: a URL, the events, and the server shows a secret once.

| Event | When |
| --- | --- |
| `package.published` | A version was published. |
| `version.retracted`, `version.unretracted` | A version was retracted or restored. |
| `package.discontinued`, `package.continued` | The discontinued flag changed. |
| `version.deleted`, `package.deleted` | Something was deleted. |

Each delivery is a `POST` with a JSON body and the header `X-Unpub-Signature: sha256=<hex>`, the HMAC-SHA256 of the body with the secret. Verify it before you trust the body:

```sh
printf 'sha256=%s\n' "$(openssl dgst -sha256 -hmac "$SECRET" -hex < body.json | sed 's/^.* //')"
```

Failed deliveries are retried after about 30 seconds, 2 minutes, 10 minutes and then hourly, five times by default. Only `https` URLs on public addresses are accepted unless you allow more with [`webhooks.allowHttp` and `webhooks.allowPrivateNetworks`](/configuration#webhooks), which a CI server on the same network needs. Like the upstream proxy, deliveries do not go through `HTTP_PROXY`.

## Audit log

Every change is recorded: logins and failed logins, users, tokens, publishes, retractions, deletions, uploaders and webhooks, each with who did it, how they authenticated and from which address. Administrators read it under **Admin → Audit log**, with filters, or through `GET /webapi/audit`.

Events are kept for good unless you set [`UNPUB_AUDIT_RETENTION_DAYS`](/configuration#audit).

## Updating

```sh
docker compose pull
docker compose up -d
docker compose exec unpub /app/unpub migrate --dry-run
docker compose exec unpub /app/unpub migrate
```

Read the [changelog](https://github.com/petrleocompel/unpubd/blob/main/CHANGELOG.md) first when you follow `latest`. Coming from unpubd 0.2, follow the [upgrade guide](/upgrade) instead.
