# Upstream proxy (pub.dev)

Registr obvykle dostává dotazy na víc, než sám hostuje: když na něj míří `PUB_HOSTED_URL`, hledá se v něm každý balíček projektu. Co se stane s balíčkem, který registr nemá, určuje `upstream.mode`.

| Režim | Balíček, který tu není hostován | Kdy ho použít |
| --- | --- | --- |
| `redirect` (výchozí) | Klient je přesměrován na upstream a stahuje odtamtud. | Registr slouží jen pro vaše vlastní balíčky. |
| `proxy` | Server ho stáhne, zkontroluje, uloží si kopii a tu podává. | Buildy musí fungovat, i když je pub.dev nedostupný, klienti nemají přístup na internet, nebo chcete řídit, co se smí instalovat. |

Balíček publikovaný tady má vždy přednost před stejnojmenným balíčkem z upstreamu.

## Redirect

Není co nastavovat. Upstream je `https://pub.dev`, pokud nenastavíte jiný:

```sh
UNPUB_UPSTREAM_URL=https://pub.dev
```

Klienti potřebují vlastní přístup k upstreamu.

## Proxy

```sh
UNPUB_UPSTREAM_MODE=proxy
```

- **Metadata** se cachují v MongoDB po dobu `upstream.cacheTtl`, výchozích 10 minut, pak se ověří znovu.
- **Archivy** se stáhnou jednou, ověří proti SHA-256, který upstream publikuje, a uloží vedle vašich balíčků pod `upstream/`. Nikdy neexpirují. První stažení verze čeká na celé stažení z upstreamu.
- Když upstream neběží, už uložené archivy se podávají dál. Metadata a dosud nestažené archivy odpovídají `502`.
- Proxované balíčky se nezobrazují ve webovém rozhraní a jejich stažení se nepočítají.
- Tokeny klientů se upstreamu nikdy neposílají. Na [soukromém registru](/cs/authentication#a-private-registry) potřebují klienti token i pro proxované balíčky.

### Nastavení

| Proměnná | Výchozí | Popis |
| --- | --- | --- |
| `UNPUB_UPSTREAM_URL` | `https://pub.dev` | Upstream registr. Bez přihlašovacích údajů v URL. |
| `UNPUB_UPSTREAM_MODE` | `redirect` | `redirect` nebo `proxy`. |
| `UNPUB_UPSTREAM_CACHE_TTL` | `10m` | Jak dlouho se metadata podávají bez dotazu na upstream. `0` se ptá pokaždé. |
| `UNPUB_UPSTREAM_ALLOWLIST` | jakýkoli balíček | Jediné proxované balíčky, oddělené čárkami. Ostatní odpovídají `404`. |
| `UNPUB_UPSTREAM_TIMEOUT` | `30s` | Jak dlouho smí upstream mlčet a jak dlouho čeká stažení na volný slot. |
| `UNPUB_UPSTREAM_MAX_ARCHIVE_BYTES` | `268435456` (256 MiB) | Největší stahovaný archiv. |
| `UNPUB_UPSTREAM_MAX_CONCURRENT_FETCHES` | `4` | Kolik archivů se stahuje najednou. Další první stažení čekají, pak odpoví `503`. |
| `UNPUB_UPSTREAM_REQUIRE_SHA256` | `true` | Odmítnout archiv, ke kterému upstream nedává hash. |
| `UNPUB_UPSTREAM_ALLOWED_ARCHIVE_HOSTS` | žádné | Další hostitelé, ze kterých smí archivy přicházet, když je upstream podává odjinud. pub.dev žádné nepotřebuje. |
| `UNPUB_UPSTREAM_ALLOW_PRIVATE_NETWORKS` | `false` | Povolit upstream na privátní adrese, pro interní zrcadlo. |
| `UNPUB_UPSTREAM_ALLOW_PUBLISH_WHEN_UNAVAILABLE` | `false` | Přijmout nové jméno balíčku, i když se upstreamu nelze zeptat, jestli ho má. |

### Omezte, co se smí instalovat

S allowlistem projdou jen vyjmenované balíčky a každé jiné jméno, které tu není hostováno, neexistuje:

```sh
UNPUB_UPSTREAM_MODE=proxy
UNPUB_UPSTREAM_ALLOWLIST=http,path,collection,meta
```

Nastavte ho vždy, když se k registru dostanou lidé, které neznáte. Bez něj stojí každý balíček a verze, o které si kdokoli řekne, jedno stažení a zůstane ve vašem úložišti.

### Jména se nemohou srazit {#names-cannot-collide}

V režimu proxy tu nelze publikovat jméno, které existuje na upstreamu: server se upstreamu zeptá, než nové jméno balíčku přijme. Dokud je upstream nedostupný, odpovídá `503`, pokud není zapnuto `upstream.allowPublishWhenUnavailable`. Dávejte svým balíčkům prefix (`acme_...`) a udělejte z toho pravidlo přes [`publish.allowedNamePrefixes`](/cs/configuration#publish).

### Síťový přístup {#network-access}

Server se k upstreamu připojuje **napřímo**. Proměnné `HTTP_PROXY` a `HTTPS_PROXY` se pro tyto požadavky záměrně nepoužívají: server si hostitele přeloží sám, odmítne privátní adresy a připojí se přesně na adresu, kterou zkontroloval.

- Kontejner potřebuje odchozí HTTPS na `pub.dev`. Síť, která pouští provoz ven jen přes forward proxy, režim proxy proti pub.dev použít nemůže.
- Interní zrcadlo na privátní adrese potřebuje `UNPUB_UPSTREAM_ALLOW_PRIVATE_NETWORKS=true`.

### Úložiště

Proxované archivy zabírají místo tak dlouho, dokud si je necháte. Lze je kdykoli odstranit, protože se na vyžádání stáhnou znovu: smažte kolekce `upstream_cache` a `upstream_archives` zároveň s částí `upstream/` v úložišti balíčků. V [záloze](/cs/operations#backup) být nemusí.

## Použití z klienta

```sh
export PUB_HOSTED_URL=https://pub.example.com
dart pub get
```

Flutter čte stejnou proměnnou. Samotné SDK a jeho artefakty enginu `flutter_*` z registru balíčků nepocházejí, takže se jich to netýká: ty se řídí proměnnou `FLUTTER_STORAGE_BASE_URL`.
