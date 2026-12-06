# Docker image

```
ghcr.io/petrleocompel/unpubd
```

Image obsahuje unpub, jeho webového klienta a certifikáty a knihovny, které program potřebuje. Nic dalšího: žádný shell, žádný správce balíčků.

## Tagy

| Tag | Co to je |
| --- | --- |
| `latest` | Aktuální stav větve `main`. |
| `unpub-3.0.0-dev.7` | Poslední image sestavený z dané verze unpub. |
| `sha-<commit>` | Jeden konkrétní build. Nikdy se nemění. |
| `1.2.3`, `1.2` | Vydání unpubd, publikuje se po pushnutí tagu `v1.2.3`. |

V produkci si připněte tag, který se nehýbe (`sha-<commit>` nebo vydání), a upgradujte záměrně: `latest` sleduje vývoj.

::: warning Tag `main`
`ghcr.io/petrleocompel/unpubd:main` je poslední image unpubd 0.2. Už se neaktualizuje, aby se nasazení, která si ho stahují automaticky, nepřepnula na verzi s jiným nastavením. Jak z něj přejít dál, popisuje [návod na upgrade](/cs/upgrade).
:::

Image se sestavují pro `linux/amd64` a `linux/arm64` a každý nese podepsaný doklad o původu buildu, který ověříte příkazem `gh attestation verify oci://ghcr.io/petrleocompel/unpubd:latest --owner petrleocompel`.

## Co je uvnitř

| | |
| --- | --- |
| Program | `/app/unpub` |
| Výchozí příkaz | `/app/unpub serve` |
| Pracovní adresář | `/app` |
| Webový klient | `/app/ui` |
| Data | `/data`, deklarováno jako volume. Balíčky se ukládají do `/data/packages`. |
| Port | `4000` |
| Uživatel | `65532:65532`, ne root |
| Kontrola stavu | `/app/unpub healthcheck`, každých 30 sekund |
| Přednastavená proměnná | `UNPUB_STORAGE_FILE_PATH=/data/packages` |

Databáze časových pásem v imagi není, takže `TZ` nemá žádný účinek: časy v logu i dny ve statistikách stahování jsou v UTC.

## Spuštění

Server potřebuje MongoDB (3.6 nebo novější) a místo, kam ukládat archivy.

```sh
docker run -d --name unpub \
  -p 4000:4000 \
  -v unpub-data:/data \
  -e UNPUB_MONGO_URI=mongodb://user:password@mongo.example.com:27017/dart_pub?authSource=admin \
  -e UNPUB_SERVER_PUBLIC_URL=https://pub.example.com \
  -e UNPUB_AUTH_ADMIN_EMAIL=you@example.com \
  -e UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters \
  ghcr.io/petrleocompel/unpubd:latest
```

Všechna nastavení jsou proměnné prostředí `UNPUB_*`, vyjmenované v [přehledu konfigurace](/cs/configuration). Funguje i konfigurační soubor: připojte ho jako `/app/unpub.yaml`, kde ho najde `serve` i kontrola stavu.

```sh
docker run -d --name unpub -p 4000:4000 -v unpub-data:/data \
  -v ./unpub.yaml:/app/unpub.yaml:ro \
  ghcr.io/petrleocompel/unpubd:latest
```

## Volumes a oprávnění

Připojte volume na `/data`, nebo na `/data/packages`. Bez něj Docker vytvoří anonymní volume a balíčky zmizí s odstraněním kontejneru.

Server běží pod uživatelem `65532`. Nový pojmenovaný volume dostane správného vlastníka sám. Adresář z hostitele nebo volume, který naplnil jiný image, musí být pro tohoto uživatele zapisovatelný:

```sh
sudo chown -R 65532:65532 /srv/unpub/packages

# nebo pro pojmenovaný volume
docker run --rm -v unpub-data:/data alpine chown -R 65532:65532 /data
```

Když není, server nastartuje, ale `/readyz` odpovídá `503` s `Permission denied` a publikování selže.

S [úložištěm S3](/cs/deployment#s3-storage) se v `/data` nic nedrží a kontejner žádný volume nepotřebuje.

## Příkazy

Image spouští příkazovou řádku unpub. Cokoli za jménem image nahradí `serve`:

```sh
docker run --rm ghcr.io/petrleocompel/unpubd:latest version
docker run --rm ghcr.io/petrleocompel/unpubd:latest --help
```

V běžícím kontejneru, se stejným nastavením jako server:

```sh
docker exec unpub /app/unpub admin list-users
docker exec unpub /app/unpub admin create-token --email you@example.com --name laptop
docker exec unpub /app/unpub migrate --dry-run
docker exec unpub /app/unpub healthcheck && echo ready
```

| Příkaz | Co dělá |
| --- | --- |
| `serve [--config path] [--host address] [--port number]` | Spustí server. |
| `admin ...` | Správa uživatelů a tokenů, viz [Uživatelé a tokeny](/cs/authentication#managing-users). |
| `migrate [--dry-run] [--rerun step]` | Provede migrace dat, viz [návod na upgrade](/cs/upgrade). |
| `healthcheck [--config path] [--port number]` | Zeptá se serveru v tomto kontejneru na `/readyz`. Návratový kód 0, když je připraven. |
| `version` | Vypíše verzi unpub. |

V imagi není shell, takže `docker exec -it unpub sh` nefunguje. Na data se podíváte připojením volume do jiného image: `docker run --rm -it -v unpub-data:/data alpine sh`.

## Stav (health)

Image deklaruje kontrolu stavu, takže `docker ps` ukáže `healthy`, jakmile odpovídá MongoDB a úložiště přijímá zápisy, a Compose na to umí počkat přes `depends_on: {unpub: {condition: service_healthy}}`.

Orchestrátory, které se ptají přes HTTP, použijí endpointy přímo:

| Endpoint | Odpověď |
| --- | --- |
| `GET /healthz` | `200`, dokud proces běží. Použijte jako liveness probe. |
| `GET /readyz` | `200`, když funguje MongoDB i úložiště, jinak `503` s podrobnostmi. Použijte jako readiness probe. |

Oba zůstávají otevřené i na soukromém registru.

## Zabezpečení kontejneru

Image funguje se souborovým systémem jen pro čtení, bez capabilities a bez eskalace oprávnění. Zapisuje do `/data` a, s úložištěm S3 v režimu proxy, do `/tmp`:

```yaml
services:
  unpub:
    image: ghcr.io/petrleocompel/unpubd:latest
    read_only: true
    tmpfs: [/tmp]
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    volumes:
      - packages:/data/packages
```

## Proměnné z unpubd 0.2

Image stále rozumí proměnným předchozího image (`MONGO_HOST`, `PRESHARED_UPLOAD_TOKENS` a dalším). Při startu je přeloží, ke každé vypíše varování a takový registr nechá soukromý. Jejich seznam je v [návodu na upgrade](/cs/upgrade#old-variables).

## Vlastní build

```sh
git clone https://github.com/petrleocompel/unpubd.git && cd unpubd
docker build -t unpubd .
```

Server i webový klient pocházejí z commitu unpub připnutého v `pubspec.yaml`. Pro jiný commit tam změňte `ref` a spusťte `dart pub get`, aby se aktualizoval `pubspec.lock`. `docker buildx build --platform linux/amd64,linux/arm64 .` sestaví obě architektury na jednom stroji bez emulace.
