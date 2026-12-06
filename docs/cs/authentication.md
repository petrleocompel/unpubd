# Uživatelé a tokeny

unpub má vlastní uživatelské účty. Žádné externí přihlašování nemá: člověk se do webového rozhraní přihlásí e-mailem a heslem, nástroje se prokazují osobními tokeny.

## Role

| Role | Smí |
| --- | --- |
| `admin` | Všechno: spravovat uživatele, publikovat do libovolného balíčku, spravovat uploadery, stahovat verze, ukončovat, mazat a převádět balíčky, spravovat webhooky, číst auditní log a nastavení. |
| `publisher` | Publikovat nové balíčky, publikovat do balíčků, které mají jeho e-mail v seznamu `uploaders`, a u nich spravovat uploadery, stažení verzí a stav ukončení. |
| `reader` | Číst a starat se o vlastní účet: změnit heslo, spravovat své tokeny se scope `read`. Má význam na [soukromém registru](#a-private-registry). |

Uploadeři balíčku jsou e-mailové adresy, porovnávají se s e-mailem uživatele bez ohledu na velikost písmen. Balíček bez uploaderů může měnit jen administrátor.

## První administrátor

Před prvním startem nastavte:

```sh
UNPUB_AUTH_ADMIN_EMAIL=you@example.com
UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters
```

Server tohoto administrátora vytvoří, když startuje **úplně bez uživatelů**. Jakmile nějaký uživatel existuje, obě proměnné se ignorují a server to zapíše do logu. Potom je můžete odstranit.

## Správa uživatelů {#managing-users}

Ve webovém rozhraní spravují administrátoři uživatele v **Admin → Users**. Z příkazové řádky umí totéž `unpub admin`, a to bez přihlášení, takže je to i cesta zpět, když se zamknete:

```sh
# S Compose souborem z rychlého startu. U instalace vytvořené příkazem
# unpubd dělá totéž "unpubd admin ...".
docker compose exec unpub /app/unpub admin <command>
```

| Příkaz | Co dělá |
| --- | --- |
| `create-user --email <address> --role <role> [--display-name <name>] [--password-stdin]` | Vytvoří uživatele. Bez hesla je to zástupný účet, který se nemůže přihlásit. |
| `set-password --email <address> [--password-stdin]` | Nastaví heslo, v terminálu se na něj zeptá. Ukončí relace daného uživatele. |
| `set-role --email <address> --role <role>` | Změní roli. |
| `disable --email <address>`, `enable --email <address>` | Zakáže nebo znovu povolí uživatele. Tokeny a relace zakázaného uživatele přestanou fungovat. |
| `list-users` | Vypíše uživatele. |
| `create-token --email <address> --name <label> [--scopes read,publish] [--expires-in 90d]` | Vypíše tajnou hodnotu nového tokenu. |

Heslo předáte tak, aby nebylo vidět ve výpisu procesů:

```sh
printf '%s' "$PASSWORD" | docker compose exec -T unpub /app/unpub \
  admin create-user --email dev@example.com --role publisher --password-stdin
```

Posledního povoleného administrátora nelze degradovat ani zakázat.

## Osobní tokeny {#personal-tokens}

Token patří uživateli a smí to, co uživatel, zúžené o své scopes:

| Scope | Povoluje |
| --- | --- |
| `read` | Čtení balíčků. |
| `publish` | Publikování a každou další změnu balíčků. |

Scope roli nikdy nerozšiřuje: token `read` nic nezmění ani administrátorovi a `reader` si může vytvořit jen tokeny `read`.

Uživatelé si tokeny vytvářejí a ruší sami v sekci **Account** webového rozhraní. Platnost se zapisuje jako `30d`, `12h`, `1y` nebo `never`. Tajná hodnota se ukáže jednou a ukládá se jen její hash.

```sh
docker compose exec unpub /app/unpub admin create-token \
  --email ci@example.com --name github-actions --scopes read --expires-in 1y
```

Tokeny nemohou spravovat uživatele, nastavovat hesla ani měnit role, ať mají jakékoli scopes. K tomu je potřeba přihlášení heslem nebo `unpub admin`.

## Soukromý registr {#a-private-registry}

Ve výchozím stavu může z registru číst každý, kdo se k serveru dostane, a token vyžadují jen změny. Aby token nebo přihlášení vyžadovalo i každé čtení:

```sh
UNPUB_AUTH_READ_ACCESS=authenticated
```

Potom:

- `dart pub get` potřebuje token, přidaný jednou přes `dart pub token add`;
- prohlížeč je přesměrován na přihlašovací stránku;
- health endpointy `/healthz` a `/readyz` zůstávají otevřené a `/metrics` se řídí [vlastním pravidlem](/cs/operations#metrics);
- odznaky potřebují token, takže na veřejných stránkách přestanou fungovat.

Lidem, kteří balíčky jen používají, dejte roli `reader`.

::: warning Přicházíte z unpubd 0.2
unpubd 0.2 chtělo token u každého požadavku. Image takový registr udrží soukromý, dokud najde staré proměnné, ale jakmile přejdete na nové, musíte `UNPUB_AUTH_READ_ACCESS=authenticated` nastavit sami. Viz [návod na upgrade](/cs/upgrade).
:::

## Statické tokeny (zastaralé)

Dvě nastavení z dřívějších verzí stále fungují a při startu zapíší varování:

| Proměnná | Vystupuje jako |
| --- | --- |
| `UNPUB_AUTH_BOOTSTRAP_TOKEN` | Administrátor s e-mailem `UNPUB_AUTH_BOOTSTRAP_EMAIL` (výchozí `admin@localhost`), který se také zapisuje jako uploader toho, co publikuje. |
| `UNPUB_AUTH_READ_TOKENS` | Čtenáři. Více tokenů oddělených čárkami. |

Smí obsahovat jen znaky `a-z A-Z 0-9 . _ ~ + / = -`. Použijte je k překlenutí upgradu a pak je nahraďte osobními tokeny, které lze rušit jednotlivě a v auditním logu jsou vidět pod svým jménem.

## Ochrana přihlášení

Po 10 neúspěšných přihlášeních během 15 minut pro jeden e-mail nebo jednu adresu klienta odpovídá přihlášení `429`, dokud okno neuplyne. Za reverzní proxy vidí server jen adresu proxy, dokud nenastavíte [`UNPUB_SERVER_TRUST_FORWARDED_FOR=true`](/cs/reverse-proxy), a překlepy jednoho člověka by pak zamkly všechny. Relace trvají 24 hodin.
