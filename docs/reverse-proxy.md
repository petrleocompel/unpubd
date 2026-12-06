# Reverse proxy and TLS

unpub speaks plain HTTP on port 4000. In production a reverse proxy in front of it terminates TLS, and that is not optional: **Dart only sends tokens over HTTPS**, so without it nobody outside `localhost` can publish or read a private registry.

## What the server needs to know

Three settings go with every reverse proxy:

```sh
UNPUB_SERVER_PUBLIC_URL=https://pub.example.com
UNPUB_SERVER_TRUST_FORWARDED_FOR=true
HOST_ADDRESS=127.0.0.1     # Compose file: only the proxy reaches port 4000
```

| Setting | Why |
| --- | --- |
| `UNPUB_SERVER_PUBLIC_URL` | The server builds the archive and upload URLs it gives to `dart pub` from it. With the wrong value clients are sent to an address they cannot reach, or to one their token does not belong to. An `https://` URL also marks the session cookie `Secure`. |
| `UNPUB_SERVER_TRUST_FORWARDED_FOR` | Take the client address from the last entry of `X-Forwarded-For`. Without it the login limit and the audit log see only the proxy, and one person's failed logins lock out everyone. Enable it **only** behind a proxy that sets the header, or clients could forge their address. |

And four things go for every proxy:

- **A host name of its own.** The public URL is an origin, without a path: `https://pub.example.com` works, `https://example.com/pub/` does not.
- **Upload size.** Archives of up to 100 MiB are accepted by default ([`publish.maxArchiveBytes`](/configuration#publish)). Give the proxy the same limit, or large packages fail with `413`.
- **Timeouts.** A publish may take up to 10 minutes ([`publish.uploadTimeout`](/configuration#publish)), and the first download of a proxied package waits for the upstream.
- **Leave the headers alone.** The web interface sends its own `Content-Security-Policy`. A proxy that adds a stricter one, or injects scripts into pages, breaks it.

## Caddy

Caddy gets and renews the certificate by itself.

```
pub.example.com {
	request_body {
		max_size 100MB
	}
	reverse_proxy 127.0.0.1:4000
}
```

Caddy appends the client address to `X-Forwarded-For` on its own.

As a service next to unpub in the Compose file, reaching it over the internal network instead of the host port:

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

with `reverse_proxy unpub:4000` in the `Caddyfile`.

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

## Traefik

With the Docker provider, as labels on the `unpub` service:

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

Traefik does not limit the size of a request body unless you add a buffering middleware.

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

`mod_proxy_http` sets `X-Forwarded-For` by itself.

## Several proxies in a row

`server.trustForwardedFor` reads the **last** entry of `X-Forwarded-For`, which is the address the nearest proxy saw. Behind a CDN or load balancer followed by your own proxy, that is the address of the CDN. Configure the proxy next to unpub to pass on the real client address as the only or the last entry, for example with the `realip` module of nginx.

## Request IDs

Every answer carries an `X-Request-Id`. When the request already has one, of 1 to 64 letters, digits, `.`, `_` or `-`, the server keeps it, so a proxy can set it and the same ID shows up in both logs.

## Checking it

```sh
curl -s https://pub.example.com/readyz
curl -s https://pub.example.com/webapi/config
```

The second answers the `publicUrl` the server believes it has. It has to be exactly the URL you just called.
