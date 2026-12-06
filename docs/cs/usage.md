# Používání registru

Všechno tady používá standardní příkazy `dart pub` a `flutter pub`. `flutter pub` bere stejné argumenty a čte stejné tokeny.

V příkladech je registr na `https://pub.example.com`. Je to hodnota [`UNPUB_SERVER_PUBLIC_URL`](/cs/configuration#server) a všude musí být zapsaná stejně.

## Přihlášení

```sh
dart pub token add https://pub.example.com
```

Vložte tajnou hodnotu [osobního tokenu](/cs/authentication#personal-tokens). Klient si ji uloží a posílá ji s každým požadavkem na tuto URL. Aby se hodnota brala z proměnné místo z výzvy, což potřebuje CI:

```sh
dart pub token add https://pub.example.com --env-var UNPUB_TOKEN
```

Klient pak čte `UNPUB_TOKEN` pokaždé, když s registrem komunikuje. `dart pub token list` ukáže, co je uloženo, `dart pub token remove https://pub.example.com` token zapomene.

::: tip HTTPS
Dart posílá tokeny jen přes HTTPS. Jedinou výjimkou je `localhost`, proto [rychlý start](/cs/quick-start) funguje i bez TLS.
:::

Když je čtení veřejné, což je výchozí stav, token je potřeba jen k publikování.

## Publikování balíčku

V `pubspec.yaml` balíčku:

```yaml
name: my_package
version: 1.0.0
publish_to: https://pub.example.com
```

```sh
dart pub publish
```

První publikování daného jména balíček vytvoří a udělá z vás jeho uploadera. Další verze mohou publikovat jeho uploadeři a administrátoři. Co smí publikace obsahovat, určují [pravidla pro publikování](/cs/configuration#publish).

Jméno balíčku musí odpovídat `[a-z_][a-z0-9_]*` a mít nejvýše 64 znaků, verze musí být sémantická.

## Závislost na balíčku

U každého balíčku, který z registru pochází, registr uveďte:

```yaml
dependencies:
  my_package:
    hosted: https://pub.example.com
    version: ^1.0.0
```

Všechno ostatní se dál bere z pub.dev. Je to explicitní způsob a funguje u každého vývojáře i v CI bez dalšího nastavování kromě tokenu.

### Nebo ho nastavte jako výchozí registr

```sh
export PUB_HOSTED_URL=https://pub.example.com
dart pub get
```

Na každý balíček bez `hosted` URL se pak klient ptá vašeho registru. Ten odpoví za balíčky, které hostuje, a u ostatních klienta pošle dál na pub.dev, nebo je v [režimu proxy](/cs/upstream-proxy) stáhne sám. Hodí se, když má veškerý provoz jít přes váš server.

## V CI

```yaml
# GitHub Actions
- uses: dart-lang/setup-dart@v1
- run: dart pub token add https://pub.example.com --env-var UNPUB_TOKEN
- run: dart pub get
  env:
    UNPUB_TOKEN: ${{ secrets.UNPUB_TOKEN }}
```

Dejte CI vlastní token, jen se scope `read`, pokud nepublikuje, a s expirací. Viz [osobní tokeny](/cs/authentication#personal-tokens).

## Stažení verze, ukončení, mazání

| Co | Kdo | Jak |
| --- | --- | --- |
| Stáhnout verzi (retract): zůstane ke stažení, nové resolvování se jí vyhne | uploadeři do 7 dnů od publikování, administrátoři kdykoli | webové rozhraní, nebo `POST /api/packages/<name>/versions/<version>/retract` (a `/unretract`) |
| Označit balíček jako ukončený (discontinued), volitelně s náhradou | uploadeři, administrátoři | webové rozhraní, nebo `PUT /api/packages/<name>/discontinue` |
| Přidat nebo odebrat uploadery | uploadeři, administrátoři | webové rozhraní, nebo `POST /api/packages/<name>/uploaders` a `DELETE /api/packages/<name>/uploaders/<email>` |
| Smazat verzi nebo balíček, převést vlastnictví | administrátoři | **Admin → Packages** ve webovém rozhraní |

Stažení verze má přednost před mazáním: smazanou verzi lze publikovat znovu s jiným obsahem a klientům, kteří mají zamčený původní hash, pak instalace selže.

Tato volání potřebují token se scope `publish`. Celé HTTP API popisuje OpenAPI dokument, který každý server vrací na `/webapi/openapi.yaml`.

## Odznaky (badges)

| URL | Ukazuje |
| --- | --- |
| `/badge/v/<package>` | poslední verzi |
| `/badge/d/<package>` | počet stažení |

Na soukromém registru potřebují token i odznaky, takže ve veřejném README nefungují.
