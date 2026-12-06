# Řešení potíží

Začněte těmito třemi příkazy:

```sh
docker compose ps                      # běží to, je to zdravé
docker compose logs --tail 100 unpub   # co to říká
curl -s http://localhost:4000/readyz   # co není připraveno
```

## Server nenastartuje

**Skončí se seznamem problémů v konfiguraci.** Server při startu kontroluje každé nastavení a každý problém pojmenuje i s proměnnou, ze které pochází. Opravte je všechny: s částečně platnou konfigurací nenastartuje.

**`failed to start` s chybou MongoDB.** Server se k MongoDB nedostane nebo se nepřihlásí.

- Je hostitel v `UNPUB_MONGO_URI` z kontejneru dostupný? V Compose je to jméno služby, `mongo`, ne `localhost`.
- Heslo se speciálními znaky musí být v URI zapsané percent-encoded.
- U přibalené MongoDB platí `MONGO_PASSWORD` jen při prvním vytvoření databáze. Pokud jste ho později změnili, vraťte ho, nebo změňte heslo v MongoDB.
- Databázový uživatel se obvykle vytváří v `admin`: URI pak potřebuje `?authSource=admin`.

**`set MONGO_PASSWORD in .env`.** Tohle hlásí samotný Compose: soubor `.env` vedle `docker-compose.yaml` chybí, nebo v něm není `MONGO_PASSWORD`.

**MongoDB nenastartuje po změně `MONGO_TAG`.** MongoDB odmítá datové soubory z vydání staršího o víc než jednu hlavní verzi. Vraťte se k tagu, který jste měli, a upgradujte po jednom vydání.

## `/readyz` odpovídá 503

Odpověď říká, která kontrola selhala.

**`storage` s `Permission denied`.** Server běží pod uživatelem `65532` a nemůže zapisovat do svého datového adresáře. Stává se to u adresářů z hostitele a u volumes, které dřívější image naplnil jako root:

```sh
docker run --rm -v unpubd_packages:/data alpine chown -R 65532:65532 /data
```

**`mongo`.** Spojení s MongoDB se ztratilo. Server se znovu nepřipojí: restartujte ho, až MongoDB zase poběží.

## Publikování selhává

**`Missing Bearer token`, nebo se `dart pub` pořád ptá na přihlášení.** Token je uložen pro jinou URL, než která se volá. URL v `dart pub token add`, `publish_to` v pubspecu a `UNPUB_SERVER_PUBLIC_URL` musí být totožné, včetně schématu, portu a rozdílu `localhost` versus `127.0.0.1`. Ověřte, čemu věří server:

```sh
curl -s http://localhost:4000/webapi/config
dart pub token list
```

**Funguje to na `localhost`, ale ne z jiných strojů.** Dart posílá tokeny jen přes HTTPS. Předřaďte [reverzní proxy s TLS](/cs/reverse-proxy) a nastavte `UNPUB_SERVER_PUBLIC_URL` na adresu s `https://`.

**`403`.** Token je platný, ale tohle nesmí:

- má jen scope `read`;
- uživatel je `reader`;
- uživatel není mezi uploadery balíčku. Administrátor ho může přidat v **Admin → Packages**.

**`413`, nebo se upload přeruší.** Archiv je větší, než dovolí reverzní proxy (`client_max_body_size` v nginx) nebo `UNPUB_PUBLISH_MAX_ARCHIVE_BYTES`, výchozích 100 MiB.

**Odmítne ho pravidlo.** Zpráva z `dart pub publish` jmenuje nastavení: prefix jména, povinný soubor, verze, která už existuje. Viz [pravidla pro publikování](/cs/configuration#publish).

**`upstream registry unavailable, cannot verify that <name> is free`.** V režimu proxy se nové jméno balíčku ověřuje proti upstreamu, na který se nepodařilo dostat. Zkuste to znovu, nebo viz [Jména se nemohou srazit](/cs/upstream-proxy#names-cannot-collide).

## `dart pub get` selhává

**`401`.** Registr je soukromý a klient pro něj nemá token: `dart pub token add <url>`. V CI zkontrolujte, že je proměnná zadaná přes `--env-var` v daném kroku nastavená.

**URL archivů míří na špatného hostitele**, třeba `http://localhost:4000` nebo interní jméno. `UNPUB_SERVER_PUBLIC_URL` není nastaveno na adresu, kterou používají klienti.

**`502` u balíčků z pub.dev.** V režimu proxy se serveru nepodařilo stáhnout z upstreamu. Potřebuje přímé odchozí HTTPS a `HTTP_PROXY` nepoužívá. Viz [Síťový přístup](/cs/upstream-proxy#network-access).

**Nesouhlasí hash archivu.** Verze byla smazána a publikována znovu s jiným obsahem, nebo je vypnuto `publish.requireVersionBump` a byla nahrazena. Klienti, kteří mají zamčený starý hash, si musí aktualizovat lockfile.

## Přihlašování

**`429` na přihlašovací stránce.** Deset neúspěšných pokusů během 15 minut pro daný e-mail nebo adresu. Počkejte, nebo, když jsou zamčeni všichni najednou, nastavte za reverzní proxy `UNPUB_SERVER_TRUST_FORWARDED_FOR=true`: bez něj má každý uživatel adresu proxy.

**Administrátor z `.env` se nemůže přihlásit.** `UNPUB_AUTH_ADMIN_EMAIL` a `UNPUB_AUTH_ADMIN_PASSWORD` se použijí jen tehdy, když server startuje bez uživatelů. Pokud už uživatelé existují, například po migraci, nastavte heslo z příkazové řádky:

```sh
docker compose exec unpub /app/unpub admin list-users
docker compose exec unpub /app/unpub admin set-password --email you@example.com
```

**Úplně zamčeno.** `unpub admin` přihlášení nepotřebuje:

```sh
docker compose exec unpub /app/unpub admin create-user --email you@example.com --role admin
docker compose exec unpub /app/unpub admin set-password --email you@example.com
```

**Relace se ztratí hned po přihlášení.** `UNPUB_SERVER_PUBLIC_URL` je `https://...`, ale web se otevírá přes čisté `http`: cookie relace je pak označena `Secure` a prohlížeč ji zpět nepošle.

## Webové rozhraní

**Prázdná stránka, nebo chybí styly a skripty.** Reverzní proxy mění stránky nebo jejich hlavičku `Content-Security-Policy`. Obojí propusťte beze změny. Stránky renderované serverem, které nepotřebují JavaScript, jsou na `/classic`.

**Registr má běžet pod cestou, třeba `/pub/`.** To podporováno není: potřebuje vlastní hostname.

## Po upgradu z unpubd 0.2

**Řádky začínající `unpubd:` v logu.** Image našel proměnné z 0.2 a přeložil je. Jsou to připomínky, ne chyby. Viz [co za vás udělá image](/cs/upgrade#old-variables).

**Balíčky jsou vidět, ale stažení odpovídá 404.** Archivy byly uvnitř starého kontejneru a nepřenesly se. Obnovte je z kopie, kterou jste si udělali, do `/data/packages` a spusťte `unpub migrate --rerun 0002`.

**Tokeny přestaly fungovat.** Tokeny z Google Secret Manageru se už nečtou a z několika `PRESHARED_UPLOAD_TOKENS` publikuje jen první. Vytvořte [osobní tokeny](/cs/authentication#personal-tokens).

**Registr může číst kdokoli.** Přešli jste na nové proměnné bez `UNPUB_AUTH_READ_ACCESS=authenticated`.

## Kde hledat pomoc

Když hlásíte problém, přiložte výstup těchto příkazů, bez tajných hodnot:

```sh
docker compose exec unpub /app/unpub version
docker compose ps
docker compose logs --tail 200 unpub
curl -s http://localhost:4000/readyz
```

a `X-Request-Id` neúspěšného požadavku, podle kterého se najde jeho řádek v logu. Issues: [github.com/petrleocompel/unpubd](https://github.com/petrleocompel/unpubd/issues).
