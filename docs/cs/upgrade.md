# Návod na upgrade

Z **unpubd 0.2** (unpub 2, image `ghcr.io/petrleocompel/unpubd:main`) na **unpubd 0.3** (unpub 3.0.0-dev.7, image `ghcr.io/petrleocompel/unpubd:latest`).

Vaše balíčky, verze i počty stažení zůstávají. Mění se způsob, jakým se server konfiguruje a jak se lidé prokazují.

::: danger Čtěte nejdřív: archivy balíčků
unpubd 0.2 ukládalo archivy balíčků **dovnitř kontejneru**, do `/unpub/packages`, pokud jste si tam sami nepřipojili volume. Odstranění nebo znovuvytvoření toho kontejneru je smaže, a `docker compose up` kontejner znovu vytvoří pokaždé, když se změní jeho image.

Zkopírujte je ven **dřív než cokoli jiného**, jak ukazuje [krok 2](#_2-save-the-archives).
:::

## Co se změnilo

| | unpubd 0.2 | unpubd 0.3 |
| --- | --- | --- |
| Server | unpub 2 s předsdílenými tokeny | unpub 3: uživatelé, role, osobní tokeny, nové webové rozhraní s administrací |
| Nastavení | `MONGO_*`, `UNPUBD_PORT`, `PRESHARED_*`, `GOOGLE_*` | `UNPUB_*`, nebo soubor `unpub.yaml` |
| Čtení | vždy vyžaduje token | ve výchozím stavu veřejné, soukromé s `UNPUB_AUTH_READ_ACCESS=authenticated` |
| Tokeny | seznamy v prostředí nebo v Google Secret Manageru | osobní tokeny uživatelů, vytvářené ve webovém rozhraní nebo přes `unpub admin` |
| Google Secret Manager, přihlášení přes Google | podporováno | **odstraněno** |
| Archivy | `/unpub/packages` v kontejneru | `/data/packages`, volume |
| Uživatel v kontejneru | root | `65532`, ne root |
| Port v kontejneru | `UNPUBD_PORT` | vždy `4000` |
| Tag image | `main` | `latest`, `sha-<commit>`, vydání. `main` zůstává posledním imagem 0.2 a už se neaktualizuje. |
| Časové pásmo | `TZ` | vždy UTC |

Dále je nové, a je dobré to vědět před upgradem:

- Jména balíčků musí odpovídat `[a-z_][a-z0-9_]*` a mít nejvýše 64 znaků. Uložený balíček s jiným jménem přestane být dostupný.
- Balíček bez seznamu `uploaders` může měnit jen administrátor.
- Endpoint `/api/secretmanager/refresh` zmizel.

## Co za vás udělá image {#old-variables}

Nový image stále čte proměnné z 0.2, aby existující nasazení nastartovalo. Každou při startu přeloží, s varováním v logu:

| Proměnná z 0.2 | Stane se z ní | Poznámky |
| --- | --- | --- |
| `MONGO_ROOT_USERNAME`, `MONGO_ROOT_PASSWORD`, `MONGO_HOST`, `MONGO_PORT` | `UNPUB_MONGO_URI` | Jako `mongodb://<user>:<password>@<host>:<port>/unpubd?authSource=admin`. Databáze je `unpubd`, tu 0.2 používalo vždy. |
| `MONGO_DATABASE` | nic | Ignorovalo ji i 0.2. |
| `UNPUBD_PORT` | `UNPUB_SERVER_PORT` | |
| `UNPUBD_HOST` | `UNPUB_SERVER_HOST` | |
| `PRESHARED_UPLOAD_TOKENS` | `UNPUB_AUTH_BOOTSTRAP_TOKEN` | **Jen první token.** Vystupuje jako administrátor. Ostatní přestanou pro publikování fungovat. |
| `PRESHARED_UPLOAD_EMAIL` | `UNPUB_AUTH_BOOTSTRAP_EMAIL` | |
| `PRESHARED_ALLOWED_TOKENS` | `UNPUB_AUTH_READ_TOKENS` | Všechny, jako čtenáři. |
| `GOOGLE_SECRET_NAME`, `GOOGLE_SECRET_REFRESH_TOKEN`, `GOOGLE_SERVICE_ACCOUNT_JSON_BASE64` | nic | Ignorují se, s varováním. Tokeny uložené v Google Secret Manageru **přestanou fungovat**. |
| `TZ` | nic | |

Když je některá ze starých proměnných přítomna a `UNPUB_AUTH_READ_ACCESS` není nastaveno, image ho nastaví na `authenticated`: registr, který byl soukromý, soukromý zůstane.

Nastavení zadané novou proměnnou `UNPUB_*` má před starou vždy přednost.

Je to most, který vás rozběhne, ne místo, kde zůstat. Statické tokeny, na které se překládá, jsou samy zastaralé, takže dokončete přechod [krokem 8](#_8-move-to-the-new-settings).

## Upgrade nasazení přes Compose {#upgrading-a-compose-deployment}

Kroky níže byly otestovány na registru vytvořeném v unpubd 0.2 na MongoDB 5.0. Služba se jmenuje `unpubd` a databázová služba `mongodb`, jako v Compose souboru ze starého README: jména upravte podle svých.

### 1. Zálohujte databázi {#_1-back-up-the-database}

```sh
docker compose exec -T mongodb sh -c \
  'mongodump --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db unpubd --archive --gzip' \
  > unpubd-0.2-db.archive.gz
```

Poznamenejte si také image, který právě běží, abyste se mohli vrátit:

```sh
docker inspect --format '{{index .RepoDigests 0}}' ghcr.io/petrleocompel/unpubd:main
```

### 2. Uložte archivy {#_2-save-the-archives}

Zastavte server, aniž byste ho odstranili, a zkopírujte archivy ven:

```sh
docker compose stop unpubd
docker cp "$(docker compose ps -aq unpubd)":/unpub/packages ./packages
ls packages | head          # <name>-<version>.tar.gz
sudo chown -R 65532:65532 ./packages
```

`chown` je potřeba, protože nový server neběží jako root. Pokud jste měli na `/unpub/packages` připojený volume, nechte si ho, dejte mu stejného vlastníka a v dalším kroku ho připojte na `/data/packages`.

### 3. Posbírejte tokeny {#_3-collect-the-tokens}

Pokud byly vaše tokeny v Google Secret Manageru, vyexportujte ten secret teď: nový server ho číst neumí. Potřebujete tokeny pro čtení a tokeny pro upload s jejich e-mailovými adresami.

### 4. Upravte Compose soubor {#_4-change-the-compose-file}

Ve službě `unpubd`:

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

- Službu `mongodb` nechte přesně tak, jak je, **včetně tagu jejího image**. MongoDB neumí přeskakovat hlavní vydání a unpub 3 funguje s každou MongoDB od 3.6.
- Pokud tokeny pocházely z Google Secret Manageru, dejte je zatím do `.env`, aby klienti fungovali dál: tokeny pro čtení do `PRESHARED_ALLOWED_TOKENS`, oddělené čárkami, a **jeden** token pro upload do `PRESHARED_UPLOAD_TOKENS` s jeho e-mailem v `PRESHARED_UPLOAD_EMAIL`. Token pro upload už nemusí být zároveň v seznamu pro čtení.
- Tokeny smí obsahovat jen znaky `a-z A-Z 0-9 . _ ~ + / = -`. S jakýmkoli jiným znakem server odmítne nastartovat a napíše to.

### 5. Spusťte nový server {#_5-start-the-new-server}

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

Zkontrolujte, že je připraven. Pokud kontrola úložiště selže s `Permission denied`, chybí `chown` z kroku 2.

```sh
curl -s http://localhost:4000/readyz
```

### 6. Zmigrujte data {#_6-migrate-the-data}

Migrace vytvoří uživatele pro každý e-mail, který nahrál nějaký balíček, a zapíše SHA-256 každého archivu, který současní klienti `dart pub` očekávají. Nejdřív se podívejte, potom ji proveďte:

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

Archiv, který v `/data/packages` chybí, se s varováním přeskočí a daná verze se dál vypisuje bez hashe. Dejte soubor na místo a spusťte `migrate --rerun 0002`.

Uživatelé, které migrace vytvoří, jsou zástupné účty: vlastní své balíčky, ale nemohou se přihlásit, dokud nedostanou heslo.

### 7. Vytvořte si administrátora {#_7-create-your-administrator}

```sh
docker compose exec unpubd /app/unpub admin create-user \
  --email you@example.com --role admin
docker compose exec unpubd /app/unpub admin set-password --email you@example.com
docker compose exec unpubd /app/unpub admin list-users
```

Přihlaste se do webového rozhraní. Vaše balíčky tam jsou a v **Admin → Users** můžete zástupným uživatelům dát heslo nebo roli.

V tuto chvíli registr funguje jako dřív: staré tokeny pro čtení čtou, první token pro upload publikuje.

### 8. Přejděte na nová nastavení {#_8-move-to-the-new-settings}

Teď nahraďte to, co most překládá.

**Tokeny.** Pro každého člověka a každou CI úlohu vytvořte osobní token a předejte ho:

```sh
docker compose exec unpubd /app/unpub admin create-user --email ci@example.com --role reader
docker compose exec unpubd /app/unpub admin create-token \
  --email ci@example.com --name ci --scopes read --expires-in 1y
```

Klienti nahradí starý token přes `dart pub token add <url>`. Lidé, kteří publikují, potřebují roli `publisher` a být uploaderem svých balíčků, což migrace zařídila každému, kdo je už dříve publikoval.

**Proměnné.** Až staré tokeny nikdo nepoužívá, přepněte službu na nové proměnné:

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

Tři věci je potřeba mít správně:

- **`UNPUB_AUTH_READ_ACCESS: authenticated`.** Bez starých proměnných už registr za vás nic soukromý neudrží. Vynechte to jen tehdy, když ho chcete mít čitelný pro každého.
- **Jméno databáze `unpubd`** v URI. Tam jsou vaše data.
- **Port.** Server teď v kontejneru naslouchá na `4000`, takže mapování je `<port hostitele>:4000`.

Spusťte ho znovu a zkontrolujte, že v logu není žádný řádek začínající `unpubd:` ani varování o `auth.bootstrapToken` nebo `auth.readTokens`.

Pak pokračujte tím, co je nové: [reverzní proxy](/cs/reverse-proxy) s `UNPUB_SERVER_TRUST_FORWARDED_FOR`, [zálohování](/cs/operations#backup) a možná [upstream proxy](/cs/upstream-proxy).

## Upgrade instalace vytvořené příkazem `unpubd` {#upgrading-an-installation-made-with-the-unpubd-command}

Příkaz drží svá nastavení v `~/.unpubd`. Nová verze instalaci z 0.2 pozná a zachová její heslo k databázi, databázi, vydání MongoDB (5.0.13) i soukromí.

```sh
# 1. Zálohujte databázi a uložte archivy, dokud staré kontejnery existují.
docker exec mongo sh -c \
  'mongodump --username root --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db unpubd --archive --gzip' \
  > unpubd-0.2-db.archive.gz
docker stop unpubd
docker cp unpubd:/unpub/packages ./unpubd-packages

# 2. Nainstalujte nový příkaz a nechte ho přepsat jeho soubory.
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install

# 3. Spusťte. Dokud starý kontejner existuje, příkaz odmítne, aby se archivy
#    nedaly ztratit omylem. Uložili jste je v kroku 1.
unpubd up --detach --discard-old-container

# 4. Dejte archivy do nového volume.
docker run --rm -v unpubd_packages:/data -v "$PWD/unpubd-packages":/old:ro alpine \
  sh -c 'cp -a /old/. /data/ && chown -R 65532:65532 /data'

# 5. Vytvořte si administrátora a zmigrujte.
unpubd admin create-user --email you@example.com --role admin
unpubd admin set-password --email you@example.com
unpubd migrate --dry-run
unpubd migrate
```

`unpubd install` se na prvního administrátora ptá, takže krok 5 potřebuje `create-user` jen tehdy, když jste to přeskočili. Předsdílené tokeny, které jste do `~/.unpubd/unpubd.yaml` přidali ručně, se přenesou a přeloží, jak je [popsáno výše](#old-variables).

## Cesta zpět

Nový server přidává kolekce a pole a existující dokumenty nechává čitelné pro 0.2, ale balíčky publikované po upgradu se ukládají v rozložení, které 0.2 nezná. Pro návrat obnovte zálohu z kroku 1 a archivy z kroku 2 s digestem image, který jste si poznamenali, a nepřepínejte jen image.

## Kontrolní seznam

- [ ] Databáze zálohována, digest starého image poznamenán
- [ ] Archivy zkopírovány ze starého kontejneru a patří uživateli `65532`
- [ ] Tokeny vyexportovány z Google Secret Manageru, pokud tam byly
- [ ] Tag image MongoDB beze změny
- [ ] `/readyz` odpovídá `ok`
- [ ] `migrate` provedeno, žádný archiv nehlášen jako chybějící
- [ ] Existuje administrátor s heslem
- [ ] Klient umí `dart pub get` i `dart pub publish`
- [ ] Osobní tokeny rozdány, staré proměnné odstraněny
- [ ] `UNPUB_AUTH_READ_ACCESS` nastaveno záměrně
