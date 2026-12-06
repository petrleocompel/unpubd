# Přehled konfigurace

Každé nastavení serveru s proměnnou prostředí, klíčem v konfiguračním souboru a výchozí hodnotou.

## Jak se nastavení čtou

Ze čtyř míst, každé přebíjí to předchozí:

1. vestavěné výchozí hodnoty;
2. konfigurační soubor: `unpub.yaml` v pracovním adresáři, což je v imagi `/app/unpub.yaml`, nebo soubor zadaný přes `serve --config <path>`;
3. proměnné prostředí;
4. přepínače `--host` a `--port` příkazu `serve`.

Server při startu zkontroluje všechno a odmítne nastartovat se seznamem všech nalezených problémů, takže překlep v hodnotě nezůstane bez povšimnutí. Neznámé proměnné `UNPUB_*` se ignorují, protože orchestrátory přidávají vlastní.

**Pojmenování.** Proměnná pro klíč je `UNPUB_<SEKCE>_<KLÍČ>` velkými písmeny, s podtržítkem mezi slovy klíče v camelCase: `server.publicUrl` je `UNPUB_SERVER_PUBLIC_URL`, `storage.s3.useSSL` je `UNPUB_STORAGE_S3_USE_SSL`.

**Hodnoty.**

| Druh | V prostředí | V souboru |
| --- | --- | --- |
| Boolean | `true` nebo `false` | `true` nebo `false` |
| Seznam | oddělený čárkami: `a,b,c` | YAML seznam |
| Doba | číslo a jednotka: `30s`, `10m`, `12h`, `7d`, `2w`, `1y` | totéž, jako řetězec |
| Velikost | počet bajtů | totéž |

Prázdná proměnná se bere jako nenastavená.

Administrátoři vidí účinnou konfiguraci, se skrytými tajnými hodnotami a zdrojem každé hodnoty, v **Admin → Settings**.

## Server {#server}

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_SERVER_HOST` | `server.host` | `0.0.0.0` | Adresa, na které server naslouchá. V kontejneru ji neměňte. |
| `UNPUB_SERVER_PORT` | `server.port` | `4000` | Port, na kterém server naslouchá. V kontejneru raději změňte publikovaný port. |
| `UNPUB_SERVER_PUBLIC_URL` | `server.publicUrl` | odvozeno z každého požadavku | Adresa, kterou používají klienti, jako origin: `https://pub.example.com`, bez cesty. Používá se v URL archivů a uploadu předávaných `dart pub`. Za reverzní proxy ji nastavte vždy. `https` také označí cookie relace jako `Secure`. |
| `UNPUB_SERVER_TRUST_FORWARDED_FOR` | `server.trustForwardedFor` | `false` | Brát adresu klienta, pro limit přihlášení a auditní log, z poslední položky `X-Forwarded-For`. Jen za [reverzní proxy](/cs/reverse-proxy), která ji nastavuje. |

## MongoDB {#mongo}

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_MONGO_URI` | `mongo.uri` | `mongodb://localhost:27017/dart_pub` | Připojovací řetězec včetně jména databáze. `mongodb://` i `mongodb+srv://`. Speciální znaky ve jméně a hesle zapište percent-encoded. MongoDB 3.6 nebo novější. |

## Úložiště {#storage}

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_STORAGE_TYPE` | `storage.type` | `file` | `file` nebo `s3`. |
| `UNPUB_STORAGE_FILE_PATH` | `storage.file.path` | `/data/packages` v imagi, jinak `unpub-packages` | Adresář pro archivy. |
| `UNPUB_STORAGE_S3_BUCKET` | `storage.s3.bucket` | | Bucket. Povinný pro `s3`. |
| `UNPUB_STORAGE_S3_REGION` | `storage.s3.region` | `AWS_DEFAULT_REGION`, `AWS_REGION` | Region. Povinný pro `s3`. |
| `UNPUB_STORAGE_S3_ENDPOINT` | `storage.s3.endpoint` | `AWS_S3_ENDPOINT`, jinak `s3.amazonaws.com` | Jméno hostitele služby S3, bez schématu. |
| `UNPUB_STORAGE_S3_PORT` | `storage.s3.port` | | Port služby S3. |
| `UNPUB_STORAGE_S3_USE_SSL` | `storage.s3.useSSL` | `true` | Použít HTTPS. |
| `UNPUB_STORAGE_S3_PATH_STYLE` | `storage.s3.pathStyle` | automaticky | Vynutit adresování path-style (`host/bucket` místo `bucket.host`). MinIO obvykle potřebuje `true`. |
| `UNPUB_STORAGE_S3_ACCESS_KEY` | `storage.s3.accessKey` | `AWS_ACCESS_KEY_ID` | Access key. |
| `UNPUB_STORAGE_S3_SECRET_KEY` | `storage.s3.secretKey` | `AWS_SECRET_ACCESS_KEY` | Secret key. |
| `UNPUB_STORAGE_S3_SESSION_TOKEN` | `storage.s3.sessionToken` | | Session token patřící k `accessKey`. Klíče převzaté z prostředí používají `AWS_SESSION_TOKEN`. |

Bez `storage.s3.accessKey` se přihlašovací údaje berou z `AWS_ACCESS_KEY_ID` a `AWS_SECRET_ACCESS_KEY`, nebo z role ECS tasku (`AWS_CONTAINER_CREDENTIALS_RELATIVE_URI`). Údaje z různých zdrojů se nikdy nemíchají. Příklady jsou v části [Úložiště S3](/cs/deployment#s3-storage).

## Upstream {#upstream}

Co se děje s balíčky, které tu nejsou hostovány. Vysvětleno v [Upstream proxy](/cs/upstream-proxy). Všechna kromě prvních dvou platí jen v režimu `proxy`.

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_UPSTREAM_URL` | `upstream.url` | `https://pub.dev` | Upstream registr. |
| `UNPUB_UPSTREAM_MODE` | `upstream.mode` | `redirect` | `redirect` posílá klienty na upstream, `proxy` z něj stahuje a nechává si kopii. |
| `UNPUB_UPSTREAM_CACHE_TTL` | `upstream.cacheTtl` | `10m` | Jak dlouho se metadata podávají bez dotazu na upstream. `0` se ptá pokaždé. Archivy neexpirují nikdy. |
| `UNPUB_UPSTREAM_ALLOWLIST` | `upstream.allowlist` | jakýkoli balíček | Jediné proxované balíčky. Ostatní odpovídají `404` a lze je publikovat tady. |
| `UNPUB_UPSTREAM_TIMEOUT` | `upstream.timeout` | `30s` | Jak dlouho smí upstream během požadavku mlčet a jak dlouho čeká první stažení na volný slot. |
| `UNPUB_UPSTREAM_ALLOWED_ARCHIVE_HOSTS` | `upstream.allowedArchiveHosts` | žádné | Hostitelé kromě toho z `upstream.url`, na které smí vést archivy a přesměrování. Jen jména hostitelů. |
| `UNPUB_UPSTREAM_REQUIRE_SHA256` | `upstream.requireSha256` | `true` | Odpovědět `502` na archiv, ke kterému upstream nedává hash. Při `false` se podá neověřený, s varováním. |
| `UNPUB_UPSTREAM_MAX_ARCHIVE_BYTES` | `upstream.maxArchiveBytes` | `268435456` (256 MiB) | Největší stahovaný archiv. |
| `UNPUB_UPSTREAM_MAX_CONCURRENT_FETCHES` | `upstream.maxConcurrentFetches` | `4` | Kolik archivů se stahuje najednou. |
| `UNPUB_UPSTREAM_ALLOW_PUBLISH_WHEN_UNAVAILABLE` | `upstream.allowPublishWhenUnavailable` | `false` | Přijmout nové jméno balíčku, s varováním, když upstream nedokáže říct, jestli ho má. |
| `UNPUB_UPSTREAM_ALLOW_PRIVATE_NETWORKS` | `upstream.allowPrivateNetworks` | `false` | Dovolit proxy stahovat z loopbacku, link-local a privátních adres. Potřeba pro interní zrcadlo. |

## Pravidla pro publikování {#publish}

Pravidla, kterými musí projít každý upload. Odmítnuté publikování ukáže důvod ve výstupu `dart pub publish`, se jménem nastavení.

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_PUBLISH_ALLOWED_NAME_PREFIXES` | `publish.allowedNamePrefixes` | jakékoli jméno | Jména balíčků musí začínat jedním z nich, třeba `acme_`. Platí i pro nové verze existujících balíčků. |
| `UNPUB_PUBLISH_MAX_ARCHIVE_BYTES` | `publish.maxArchiveBytes` | `104857600` (100 MiB) | Největší přijímaný archiv. Reverzní proxy potřebuje stejný limit. |
| `UNPUB_PUBLISH_MAX_UNPACKED_BYTES` | `publish.maxUnpackedBytes` | `536870912` (512 MiB) | Největší velikost, na kterou se archiv smí rozbalit. |
| `UNPUB_PUBLISH_REQUIRED_FILES` | `publish.requiredFiles` | žádné | Soubory, které archiv musí mít v kořeni, bez ohledu na velikost písmen, třeba `README.md,CHANGELOG.md,LICENSE`. |
| `UNPUB_PUBLISH_REJECT_OLDER_THAN_LATEST` | `publish.rejectOlderThanLatest` | `false` | Odmítnout verzi nižší než nejvyšší nestaženou. |
| `UNPUB_PUBLISH_REQUIRE_VERSION_BUMP` | `publish.requireVersionBump` | `true` | Odmítnout verzi, která už existuje. Při `false` ji opětovné publikování nahradí a klientům, kteří si zapsali její hash, instalace selže. |
| `UNPUB_PUBLISH_RETRACTION_WINDOW` | `publish.retractionWindow` | `7d` | Jak dlouho po publikování smí verzi stáhnout někdo, kdo není administrátor. `0` je bez omezení. |
| `UNPUB_PUBLISH_UPLOAD_TIMEOUT` | `publish.uploadTimeout` | `10m` | Jak dlouho smí trvat uložení nahraného archivu. Musí zůstat pod 15 minutami. |

## Autentizace {#auth}

Vysvětleno v [Uživatelé a tokeny](/cs/authentication).

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_AUTH_ADMIN_EMAIL` | `auth.admin.email` | | První administrátor, vytvoří se, když server startuje bez uživatelů. Nastavte spolu s heslem. |
| `UNPUB_AUTH_ADMIN_PASSWORD` | `auth.admin.password` | | Heslo tohoto administrátora, aspoň 8 znaků. |
| `UNPUB_AUTH_READ_ACCESS` | `auth.readAccess` | `public` | `public`: číst může kdokoli. `authenticated`: každá cesta potřebuje token nebo přihlášení, kromě health endpointů a samotného přihlášení. |
| `UNPUB_AUTH_BOOTSTRAP_TOKEN` | `auth.bootstrapToken` | | Zastaralé. Statický token, který vystupuje jako administrátor. |
| `UNPUB_AUTH_BOOTSTRAP_EMAIL` | `auth.bootstrapEmail` | `admin@localhost` | E-mail identity za `auth.bootstrapToken`, zapisuje se jako uploader toho, co publikuje. |
| `UNPUB_AUTH_READ_TOKENS` | `auth.readTokens` | | Zastaralé. Statické tokeny, které vystupují jako čtenáři. |

## Auditní log {#audit}

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_AUDIT_RETENTION_DAYS` | `audit.retentionDays` | `0` | Kolik dní se auditní události uchovávají, nejvýše 36500. `0` je nechává napořád. |

## Webhooky {#webhooks}

Samotné webhooky se vytvářejí ve webovém rozhraní, viz [Provoz](/cs/operations#webhooks).

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_WEBHOOKS_ENABLED` | `webhooks.enabled` | `true` | Řadit a doručovat události webhooků. |
| `UNPUB_WEBHOOKS_TIMEOUT` | `webhooks.timeout` | `10s` | Jak dlouho smí trvat jeden pokus o doručení, nejvýše `5m`. |
| `UNPUB_WEBHOOKS_MAX_ATTEMPTS` | `webhooks.maxAttempts` | `5` | Počet pokusů, než se doručení vzdá, 1 až 20. |
| `UNPUB_WEBHOOKS_ALLOW_HTTP` | `webhooks.allowHttp` | `false` | Přijímat i URL webhooků s čistým `http`. |
| `UNPUB_WEBHOOKS_ALLOW_PRIVATE_NETWORKS` | `webhooks.allowPrivateNetworks` | `false` | Dovolit webhookům mířit na loopback, link-local a privátní adresy, třeba na CI server ve stejné síti. |
| `UNPUB_WEBHOOKS_RETENTION_DAYS` | `webhooks.retentionDays` | `30` | Kolik dní se uchovávají dokončená doručení, nejvýše 36500. `0` je nechává. |

## Metriky {#metrics}

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_METRICS_ENABLED` | `metrics.enabled` | `true` | Podávat metriky pro Prometheus na `/metrics`. |
| `UNPUB_METRICS_TOKEN` | `metrics.token` | | Bearer token pro scraper. Když je nastaven, `/metrics` potřebuje jeho, nebo administrátora. |

## Webové rozhraní {#ui}

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_UI_MODE` | `ui.mode` | `spa` v imagi | `spa`: webový klient na `/` a stránky renderované serverem, které fungují bez JavaScriptu, pod `/classic`. `ssr`: tyto stránky na `/` a webový klient pod `/app`. |
| `UNPUB_UI_ASSETS_DIR` | `ui.assetsDir` | `/app/ui` | Adresář se sestaveným webovým klientem. Image ho tam už má. |

## Logování {#logging}

| Proměnná | Klíč | Výchozí | Popis |
| --- | --- | --- | --- |
| `UNPUB_LOGGING_LEVEL` | `logging.level` | `info` | `debug`, `info`, `warning`, `error` nebo `off`. |
| `UNPUB_LOGGING_FORMAT` | `logging.format` | `text` | `text`, nebo `json` pro sběrač logů. |

## Proměnné Compose souboru

Patří k souboru [`docker-compose.yaml`](/cs/deployment#compose-with-mongodb), ne k serveru. Čtou se z `.env`.

| Proměnná | Výchozí | Popis |
| --- | --- | --- |
| `MONGO_PASSWORD` | povinná | Heslo uživatele `root` přibalené MongoDB. |
| `MONGO_TAG` | `7` | Tag image `mongo`. |
| `UNPUBD_TAG` | `latest` | Tag image unpubd. |
| `HOST_PORT` | `4000` | Port na hostiteli. |
| `HOST_ADDRESS` | `0.0.0.0` | Adresa na hostiteli. |

## Další proměnné, které server čte

| Proměnná | Popis |
| --- | --- |
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | Přihlašovací údaje k S3, když není nastaven `storage.s3.accessKey`. |
| `AWS_DEFAULT_REGION`, `AWS_REGION`, `AWS_S3_ENDPOINT` | Výchozí hodnoty pro region a endpoint S3. |
| `AWS_CONTAINER_CREDENTIALS_RELATIVE_URI` | Nastavuje ECS: přihlašovací údaje dodá role tasku. |
| `TMPDIR` | Kam se s úložištěm S3 odkládají proxované archivy. Výchozí je `/tmp`. |

## Proměnné z unpubd 0.2 {#legacy}

Image jim stále rozumí a při startu je s varováním přeloží. Přejděte na nové: tabulka je v [návodu na upgrade](/cs/upgrade#old-variables).

## Kompletní soubor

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

Komentovaný příklad všech klíčů je [`unpub.example.yaml`](https://github.com/petrleocompel/unpub/blob/master/unpub.example.yaml) v repozitáři unpub.
