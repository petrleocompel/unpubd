# Provoz a zálohování

## Stav (health)

| Endpoint | Odpověď |
| --- | --- |
| `GET /healthz` | `200`, dokud proces běží. |
| `GET /readyz` | `200`, když MongoDB odpovídá a úložiště přijme zápis. Jinak `503` s kontrolou, která selhala. |

```sh
curl -s https://pub.example.com/readyz
```

```json
{"status":"ok","checks":{"mongo":{"status":"ok"},"storage":{"status":"ok"}}}
```

Image spouští stejnou kontrolu jako svůj Docker healthcheck, takže `docker ps` ukazuje `healthy` nebo `unhealthy`.

::: warning Po ztrátě MongoDB
Jakmile server ztratí spojení s MongoDB, znovu se nepřipojí. `/readyz` pak odpovídá `503`, dokud se proces nerestartuje. Docker sám nezdravý kontejner nerestartuje: restartujte ho (`docker compose restart unpub`), nebo použijte orchestrátor, který na probe reaguje.
:::

## Logy

Server píše na standardní výstup: jeden řádek za požadavek, s metodou, cestou, stavem, dobou trvání a ID požadavku, a vlastní zprávy.

```sh
docker compose logs -f unpub
```

```sh
UNPUB_LOGGING_FORMAT=json     # pro sběrač logů
UNPUB_LOGGING_LEVEL=debug     # při hledání problému
```

Každá odpověď má hlavičku `X-Request-Id` a chybová stránka nebo JSON chyba se stavem `5xx` ukazuje totéž ID. Vyžádejte si ho od toho, kdo problém hlásí, a najděte řádek se stack trace:

```sh
docker compose logs unpub | grep 4f6c0d2e9a...
```

Hesla, tajné hodnoty tokenů ani přihlašovací údaje z MongoDB URI se v logu nikdy neobjeví.

## Spouštění a zastavování

Na `SIGTERM`, který posílá `docker stop` i `docker compose down`, přestane server přijímat spojení, až 30 sekund dokončuje rozpracované požadavky a zavře MongoDB. Docker ve výchozím stavu čeká 10 sekund, než kontejner zabije. Aby dlouhé uploady doběhly:

```yaml
services:
  unpub:
    stop_grace_period: 35s
```

## Metriky {#metrics}

`GET /metrics` odpovídá v textovém formátu Prometheus: požadavky podle cesty, metody a stavu, doby odpovědí, stažení, publikování, stahování z upstreamu, doručování webhooků, počet balíčků a verzí, velikost úložiště a jestli odpovídá MongoDB.

Kdo je smí číst:

| | Bez `metrics.token` | S `metrics.token` |
| --- | --- | --- |
| Veřejný registr | kdokoli | token, nebo administrátor |
| Soukromý registr | administrátor | token, nebo administrátor |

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

Token neotevírá nic kromě `/metrics`. `UNPUB_METRICS_ENABLED=false` endpoint odstraní. Užitečné alerty: `unpub_mongo_up == 0`, rostoucí četnost `unpub_http_requests_total{status=~"5.."}` a `unpub_webhook_deliveries_total{result="failed"}`.

## Zálohování {#backup}

Zálohujte MongoDB a úložiště balíčků společně, **MongoDB jako první**. Archiv bez záznamu v databázi jen přebývá a uklidí se, ale záznam bez archivu je verze, kterou nikdo nestáhne.

### Co uchovat

| Kolekce | Zálohovat | Proč |
| --- | --- | --- |
| `packages` | ano | Verze, pubspecy, README, uploadeři. |
| `users`, `tokens` | ano | Účty a hashe tokenů. |
| `stats`, `version_stats` | ano | Počty stažení. |
| `webhooks` | ano | Webhooky včetně jejich tajemství: dump chraňte. |
| `audit` | pokud potřebujete historii | |
| `migrations` | ano | Které migrace proběhly. |
| `admin_set`, `webhook_deliveries` | volitelně | Obnoví se samy, resp. jde jen o log doručení. |
| `upstream_cache`, `upstream_archives` | ne | Stáhnou se z upstreamu znovu. |
| `sessions`, `upload_reservations`, `object_locks` | ne | Krátkodobé. |

V úložišti balíčků vynechte `.unpub-tmp/` a také `upstream/`, pokud si proxované archivy nenecháváte.

### S Compose souborem

```sh
# 1. Databáze, jako jeden komprimovaný soubor.
docker compose exec -T mongo sh -c \
  'mongodump --username root --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db dart_pub --archive --gzip' \
  > unpub-db-$(date +%F).archive.gz

# 2. Balíčky.
docker run --rm -v unpubd_packages:/data:ro -v "$PWD":/backup alpine \
  tar czf /backup/unpub-packages-$(date +%F).tar.gz --exclude .unpub-tmp -C /data .
```

Instalace vytvořená příkazem `unpubd` používá databázi `unpubd` místo `dart_pub`.

S úložištěm S3 zapněte na bucketu verzování nebo replikaci, nebo ho kopírujte: `aws s3 sync s3://my-packages backup/ --exclude '.unpub-tmp/*' --exclude '.unpub/*'`.

### Obnova

Zastavte server, obnovte **nejdřív balíčky**, potom databázi, a nastartujte:

```sh
docker compose stop unpub

docker run --rm -v unpubd_packages:/data -v "$PWD":/backup alpine \
  sh -c 'tar xzf /backup/unpub-packages-2026-12-01.tar.gz -C /data && chown -R 65532:65532 /data'

docker compose exec -T mongo sh -c \
  'mongorestore --username root --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --drop --archive --gzip' \
  < unpub-db-2026-12-01.archive.gz

docker compose start unpub
docker compose exec unpub /app/unpub migrate --dry-run   # mělo by plánovat 0 změn
```

Indexy si server při startu vytvoří znovu. Obnovu si jednou vyzkoušejte dřív, než ji budete potřebovat.

## Webhooky {#webhooks}

Webhooky oznamují jinému systému, třeba CI nebo chatu, že se balíček změnil. Administrátoři je vytvářejí v **Admin → Webhooks**: URL, události, a server jednou ukáže tajemství.

| Událost | Kdy |
| --- | --- |
| `package.published` | Byla publikována verze. |
| `version.retracted`, `version.unretracted` | Verze byla stažena nebo obnovena. |
| `package.discontinued`, `package.continued` | Změnil se příznak ukončení. |
| `version.deleted`, `package.deleted` | Něco bylo smazáno. |

Každé doručení je `POST` s JSON tělem a hlavičkou `X-Unpub-Signature: sha256=<hex>`, což je HMAC-SHA256 těla s tajemstvím. Ověřte ho, než tělu uvěříte:

```sh
printf 'sha256=%s\n' "$(openssl dgst -sha256 -hmac "$SECRET" -hex < body.json | sed 's/^.* //')"
```

Neúspěšná doručení se opakují zhruba po 30 sekundách, 2 minutách, 10 minutách a pak každou hodinu, ve výchozím stavu pětkrát. Přijímají se jen `https` URL na veřejných adresách, pokud nepovolíte víc přes [`webhooks.allowHttp` a `webhooks.allowPrivateNetworks`](/cs/configuration#webhooks), což potřebuje CI server ve stejné síti. Stejně jako upstream proxy ani doručování nejde přes `HTTP_PROXY`.

## Auditní log

Zaznamenává se každá změna: přihlášení i neúspěšná přihlášení, uživatelé, tokeny, publikování, stažení verzí, mazání, uploadeři a webhooky, vždy s tím, kdo to udělal, jak se prokázal a z jaké adresy. Administrátoři ho čtou v **Admin → Audit log**, s filtry, nebo přes `GET /webapi/audit`.

Události se uchovávají napořád, dokud nenastavíte [`UNPUB_AUDIT_RETENTION_DAYS`](/cs/configuration#audit).

## Aktualizace

```sh
docker compose pull
docker compose up -d
docker compose exec unpub /app/unpub migrate --dry-run
docker compose exec unpub /app/unpub migrate
```

Když sledujete `latest`, přečtěte si nejdřív [changelog](https://github.com/petrleocompel/unpubd/blob/main/CHANGELOG.md). Při přechodu z unpubd 0.2 postupujte místo toho podle [návodu na upgrade](/cs/upgrade).
