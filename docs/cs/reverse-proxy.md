# Reverzní proxy a TLS

unpub mluví čistým HTTP na portu 4000. V produkci před ním stojí reverzní proxy, která ukončuje TLS, a není to volitelné: **Dart posílá tokeny jen přes HTTPS**, takže bez něj nikdo mimo `localhost` nemůže publikovat ani číst ze soukromého registru.

## Co musí server vědět

Ke každé reverzní proxy patří tři nastavení:

```sh
UNPUB_SERVER_PUBLIC_URL=https://pub.example.com
UNPUB_SERVER_TRUST_FORWARDED_FOR=true
HOST_ADDRESS=127.0.0.1     # Compose soubor: na port 4000 se dostane jen proxy
```

| Nastavení | Proč |
| --- | --- |
| `UNPUB_SERVER_PUBLIC_URL` | Server z něj skládá URL archivů a uploadu, které dává `dart pub`. Se špatnou hodnotou jsou klienti posíláni na adresu, na kterou se nedostanou, nebo ke které nepatří jejich token. URL s `https://` navíc označí cookie relace jako `Secure`. |
| `UNPUB_SERVER_TRUST_FORWARDED_FOR` | Bere adresu klienta z poslední položky `X-Forwarded-For`. Bez něj vidí limit přihlášení i auditní log jen proxy a neúspěšná přihlášení jednoho člověka zamknou všechny. Zapněte ho **jen** za proxy, která hlavičku nastavuje, jinak by si klienti mohli adresu podvrhnout. |

A čtyři věci platí pro každou proxy:

- **Vlastní hostname.** Veřejná URL je origin, bez cesty: `https://pub.example.com` funguje, `https://example.com/pub/` ne.
- **Velikost uploadu.** Ve výchozím stavu se přijímají archivy do 100 MiB ([`publish.maxArchiveBytes`](/cs/configuration#publish)). Dejte proxy stejný limit, jinak velké balíčky skončí chybou `413`.
- **Timeouty.** Publikování může trvat až 10 minut ([`publish.uploadTimeout`](/cs/configuration#publish)) a první stažení proxovaného balíčku čeká na upstream.
- **Hlavičky nechte být.** Webové rozhraní posílá vlastní `Content-Security-Policy`. Proxy, která přidá přísnější, nebo do stránek vkládá skripty, ho rozbije.

## Caddy

Caddy si certifikát získá a obnovuje sám.

```
pub.example.com {
	request_body {
		max_size 100MB
	}
	reverse_proxy 127.0.0.1:4000
}
```

Adresu klienta přidává Caddy do `X-Forwarded-For` sám.

Jako služba vedle unpub v Compose souboru, která se k němu dostane přes interní síť místo portu hostitele:

```yaml
services:
  caddy:
    image: caddy:2
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile:ro
      - caddy-data:/data
    depends_on:
      unpub:
        condition: service_healthy

volumes:
  caddy-data:
```

s `reverse_proxy unpub:4000` v souboru `Caddyfile`.

## nginx

```nginx
server {
    listen 443 ssl;
    http2 on;
    server_name pub.example.com;

    ssl_certificate     /etc/letsencrypt/live/pub.example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/pub.example.com/privkey.pem;

    # The largest archive a publish may upload.
    client_max_body_size 100m;

    location / {
        proxy_pass http://127.0.0.1:4000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        # Stream uploads to the server instead of buffering them on disk.
        proxy_request_buffering off;
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
    }
}

server {
    listen 80;
    server_name pub.example.com;
    return 301 https://$host$request_uri;
}
```

`client_max_body_size` je největší archiv, který smí publikování nahrát. `proxy_request_buffering off` posílá upload serveru průběžně, místo aby ho proxy nejdřív ukládala na disk.

## Traefik

S Docker providerem, jako labely na službě `unpub`:

```yaml
services:
  unpub:
    image: ghcr.io/petrleocompel/unpubd:latest
    labels:
      traefik.enable: "true"
      traefik.http.routers.unpub.rule: Host(`pub.example.com`)
      traefik.http.routers.unpub.entrypoints: websecure
      traefik.http.routers.unpub.tls.certresolver: letsencrypt
      traefik.http.services.unpub.loadbalancer.server.port: "4000"
    environment:
      UNPUB_SERVER_PUBLIC_URL: https://pub.example.com
      UNPUB_SERVER_TRUST_FORWARDED_FOR: "true"
```

Traefik velikost těla požadavku neomezuje, dokud nepřidáte buffering middleware.

## Apache

```apache
<VirtualHost *:443>
    ServerName pub.example.com

    SSLEngine on
    SSLCertificateFile    /etc/letsencrypt/live/pub.example.com/fullchain.pem
    SSLCertificateKeyFile /etc/letsencrypt/live/pub.example.com/privkey.pem

    ProxyPreserveHost On
    ProxyPass        / http://127.0.0.1:4000/
    ProxyPassReverse / http://127.0.0.1:4000/
    ProxyTimeout 600

    # 100 MiB
    LimitRequestBody 104857600
</VirtualHost>
```

`mod_proxy_http` nastavuje `X-Forwarded-For` sám.

## Více proxy za sebou

`server.trustForwardedFor` čte **poslední** položku `X-Forwarded-For`, tedy adresu, kterou viděla nejbližší proxy. Za CDN nebo load balancerem, po kterém následuje vaše vlastní proxy, je to adresa CDN. Nastavte proxy vedle unpub tak, aby skutečnou adresu klienta předávala jako jedinou nebo poslední položku, například modulem `realip` v nginx.

## ID požadavků

Každá odpověď nese `X-Request-Id`. Když ho požadavek už má, o délce 1 až 64 písmen, číslic, `.`, `_` nebo `-`, server si ho ponechá, takže ho může nastavit proxy a stejné ID se objeví v obou lozích.

## Kontrola

```sh
curl -s https://pub.example.com/readyz
curl -s https://pub.example.com/webapi/config
```

Druhý příkaz vrátí `publicUrl`, o kterém je server přesvědčen, že ho má. Musí to být přesně ta URL, kterou jste právě zavolali.
