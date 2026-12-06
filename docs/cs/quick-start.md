# Rychlý start

Registr s MongoDB na jednom stroji za pět minut. Potřebujete Docker s pluginem Compose (`docker compose version` vrátí 2.24 nebo novější).

## 1. Stáhněte Compose soubor

```sh
mkdir unpubd && cd unpubd
curl -fsSLO https://raw.githubusercontent.com/petrleocompel/unpubd/main/docker-compose.yaml
```

<<< @/../docker-compose.yaml

## 2. Zapište nastavení

Vedle něj vytvořte soubor `.env`:

```sh
MONGO_PASSWORD=replace-with-a-long-random-string
UNPUB_AUTH_ADMIN_EMAIL=you@example.com
UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters
UNPUB_SERVER_PUBLIC_URL=http://localhost:4000
```

Dobré heslo vyrobí `openssl rand -hex 24`. Soubor si pak nechte pro sebe: `chmod 600 .env`.

| Proměnná | Co to je |
| --- | --- |
| `MONGO_PASSWORD` | Heslo uživatele `root` přibalené MongoDB. Nastavuje se při prvním vytvoření databáze, takže ho později neměňte. Jen písmena a číslice: stane se součástí URL. |
| `UNPUB_AUTH_ADMIN_EMAIL`, `UNPUB_AUTH_ADMIN_PASSWORD` | První administrátor. Vytvoří se, když server startuje bez jediného uživatele. Heslo aspoň 8 znaků. Jakmile nějaký uživatel existuje, ignoruje se. |
| `UNPUB_SERVER_PUBLIC_URL` | Adresa, kterou používají klienti, bez cesty. Server ji vkládá do URL pro stahování a nahrávání, které předává `dart pub`, takže to musí být adresa, kterou klienti opravdu používají. |

Compose soubor čte ještě `HOST_PORT` (4000), `HOST_ADDRESS` (`0.0.0.0`), `UNPUBD_TAG` (`latest`) a `MONGO_TAG` (`7`). Každá další proměnná `UNPUB_*`, kterou do `.env` napíšete, se dostane k serveru: viz [přehled konfigurace](/cs/configuration).

## 3. Spusťte to

```sh
docker compose up -d
docker compose ps        # obě služby přejdou do stavu "healthy"
curl http://localhost:4000/readyz
```

```json
{"status":"ok","checks":{"mongo":{"status":"ok"},"storage":{"status":"ok"}}}
```

Otevřete <http://localhost:4000> a přihlaste se jako administrátor z `.env`.

## 4. Vytvořte token a publikujte

`dart pub` se přihlašuje osobním tokenem. Vytvořte ho ve webovém rozhraní v sekci **Account**, nebo z příkazové řádky:

```sh
docker compose exec unpub /app/unpub admin create-token \
  --email you@example.com --name laptop
```

Tajná hodnota se vypíše jen jednou. Předejte ji Dart klientovi:

```sh
dart pub token add http://localhost:4000
```

V `pubspec.yaml` balíčku nasměrujte publikování na registr a publikujte:

```yaml
publish_to: http://localhost:4000
```

```sh
dart pub publish
```

::: warning URL se musí shodovat
`dart pub` posílá token jen na přesně tu URL, pro kterou byl přidán. Použijte stejnou URL v `dart pub token add`, v `publish_to` i v `UNPUB_SERVER_PUBLIC_URL`: `http://localhost:4000` a `http://127.0.0.1:4000` jsou pro něj dva různé servery.
:::

## 5. Použijte balíček jako závislost

```yaml
dependencies:
  my_package:
    hosted: http://localhost:4000
    version: ^1.0.0
```

## Kam dál

- Klienti z jiných strojů potřebují HTTPS: předřaďte [reverzní proxy](/cs/reverse-proxy). Dart posílá tokeny jen přes HTTPS, výjimkou je `localhost`.
- Udělejte registr [soukromý](/cs/authentication#a-private-registry), aby token vyžadovalo i čtení.
- Uchovávejte kopie toho, co berete z pub.dev, pomocí [upstream proxy](/cs/upstream-proxy).
- Než se na registr začnete spoléhat, nastavte [zálohování](/cs/operations#backup).
