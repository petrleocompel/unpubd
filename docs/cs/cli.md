# Příkaz unpubd

`unpubd` nastaví a provozuje registr na jednom stroji: zapíše [Compose soubor](/cs/deployment#compose-with-mongodb) a jeho nastavení do `~/.unpubd` a ovládá Docker za vás. Je to pohodlí. Všechno, co dělá, lze udělat přímo přes `docker compose`.

## Instalace

Potřebujete Dart SDK, Docker a plugin Docker Compose.

```sh
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install
```

`install` položí pár otázek, zapíše soubory a stáhne image:

| Otázka | Význam |
| --- | --- |
| Port on this machine | Kde je registr dostupný. Výchozí je `4000`. |
| Public URL | Jak registru říkají klienti, výchozí `http://localhost:<port>`. S [reverzní proxy](/cs/reverse-proxy) její adresa s `https://`. |
| Who may read packages | `public`, nebo `authenticated` pro [soukromý registr](/cs/authentication#a-private-registry). |
| Email a heslo prvního administrátora | Vytvoří se při prvním startu registru. |

Pak ho spusťte:

```sh
unpubd up --detach
unpubd doctor
```

## Příkazy

| Příkaz | Co dělá |
| --- | --- |
| `unpubd install` | Zeptá se na nastavení, zapíše soubory, stáhne image. |
| `unpubd config` | Zeptá se znovu a soubory přepíše. Projeví se po `unpubd up --detach`. |
| `unpubd up [--detach]` | Spustí MongoDB a registr. Bez `--detach` zůstane v popředí a Ctrl-C ho zastaví. |
| `unpubd down` | Zastaví a odstraní kontejnery. Data zůstanou ve volumes. |
| `unpubd pull` | Stáhne nejnovější image. Následujte ho příkazem `unpubd up --detach`. |
| `unpubd doctor` | Ukáže nastavení, kontejnery a jestli je registr připraven. |
| `unpubd admin ...` | Spustí [`unpub admin`](/cs/authentication#managing-users) v kontejneru: uživatelé a tokeny. |
| `unpubd migrate ...` | Spustí `unpub migrate` v kontejneru. |
| `unpubd reset` | **Smaže** kontejnery i volumes, se všemi balíčky a uživateli. Nejdřív se zeptá. |

```sh
unpubd admin create-token --email you@example.com --name laptop
unpubd admin create-user --email dev@example.com --role publisher
unpubd admin list-users
```

## `unpub` a `funpub`

Dvě zkratky, které se nainstalují s ním. Spouštějí `dart pub` a `flutter pub` s `PUB_HOSTED_URL` namířeným na lokální registr, takže projekt resolvuje přes něj, aniž byste měnili své prostředí:

```sh
unpub get          # dart pub get přes registr
funpub get         # flutter pub get přes registr
```

## Soubory

| Soubor | Obsah |
| --- | --- |
| `~/.unpubd/unpubd.yaml` | Vaše odpovědi a vygenerované heslo k databázi. |
| `~/.unpubd/docker-compose.yaml` | Compose soubor. Přepisují ho `install` a `config`. |
| `~/.unpubd/.env` | Proměnné pro Compose a pro server. |

Proměnnou `UNPUBD_PATH` je přesunete do jiného adresáře.

### Další nastavení

`unpubd.yaml` má pár klíčů, na které se otázky neptají:

| Klíč | Výchozí | Význam |
| --- | --- | --- |
| `image_tag` | `latest` | Tag image unpubd. |
| `mongo_tag` | `7` | Tag image `mongo`. |
| `unpub_host` | `0.0.0.0` | Adresa na tomto stroji. `127.0.0.1` za reverzní proxy na stejném stroji. |
| `mongo_database` | `unpubd` | Jméno databáze. |

Každé další nastavení serveru patří do `~/.unpubd/.env` jako [proměnná `UNPUB_*`](/cs/configuration). Příkaz přepisuje jen řádky, které spravuje, a ty vaše nechává:

```sh
echo 'UNPUB_UPSTREAM_MODE=proxy' >> ~/.unpubd/.env
unpubd up --detach
```

## Práce přímo s Compose

Adresář je obyčejný Compose projekt jménem `unpubd`:

```sh
cd ~/.unpubd
docker compose ps
docker compose logs -f unpub
```

Volumes jsou `unpubd_mongodata` a `unpubd_packages`. Příkazy pro [zálohování](/cs/operations#backup) platí tak, jak jsou, se jménem databáze `unpubd`.

## Přechod z unpubd 0.2

Viz [Upgrade instalace vytvořené příkazem unpubd](/cs/upgrade#upgrading-an-installation-made-with-the-unpubd-command). `unpubd up` odmítne nastartovat, dokud existuje kontejner z 0.2, protože jsou v něm archivy balíčků.
