---
layout: home

hero:
  name: unpubd
  text: Vlastní registr balíčků pro Dart a Flutter
  tagline: Hotový Docker image serveru unpub, soukromého Dart Pub serveru na vlastním hostingu, a všechno, co je potřeba k jeho nasazení a provozu.
  image:
    src: /logo.svg
    alt: unpubd
  actions:
    - theme: brand
      text: Rychlý start
      link: /cs/quick-start
    - theme: alt
      text: Upgrade z 0.2
      link: /cs/upgrade
    - theme: alt
      text: GitHub
      link: https://github.com/petrleocompel/unpubd

features:
  - title: Jeden malý image
    details: Server i jeho webový klient v 30MB imagi bez shellu, pro amd64 i arm64, spuštěný pod neprivilegovaným uživatelem. Přidejte MongoDB a máte registr.
    link: /cs/docker-image
  - title: Soukromý, když je potřeba
    details: Uživatelské účty s rolemi, osobní API tokeny pro dart pub a CI a přepínač, po kterém i každé čtení vyžaduje token.
    link: /cs/authentication
  - title: Zrcadlo pub.dev
    details: Balíčky, které nehostujete, se přesměrují na pub.dev, nebo se stáhnou, ověří a uloží, takže buildy fungují, i když upstream neodpovídá.
    link: /cs/upstream-proxy
  - title: Připravený na provoz
    details: Health endpointy, metriky pro Prometheus, auditní log, webhooky, pravidla pro publikování, úložiště na disku nebo v S3 a popsané zálohování.
    link: /cs/operations
---

## Co tu najdete

[unpub](https://github.com/petrleocompel/unpub) je samotný registr: jeden program, který mluví protokolem `dart pub` a `flutter pub`, metadata balíčků drží v MongoDB, archivy na disku nebo v S3 a má webové rozhraní s administrací.

**unpubd** je způsob, jak ho provozovat:

- image `ghcr.io/petrleocompel/unpubd`, sestavený z konkrétního commitu unpub, aktuálně **3.0.0-dev.7**;
- [Compose soubor](/cs/quick-start), který ho spustí i s MongoDB;
- [příkaz `unpubd`](/cs/cli), který tohle všechno nastaví na jednom stroji;
- tato dokumentace: [varianty nasazení](/cs/deployment), [reverzní proxy](/cs/reverse-proxy), [všechna nastavení](/cs/configuration) a [upgrade z unpubd 0.2](/cs/upgrade).

```sh
docker run -d --name unpub -p 4000:4000 -v unpub-data:/data \
  -e UNPUB_MONGO_URI=mongodb://mongo.example.com:27017/dart_pub \
  -e UNPUB_SERVER_PUBLIC_URL=https://pub.example.com \
  -e UNPUB_AUTH_ADMIN_EMAIL=you@example.com \
  -e UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters \
  ghcr.io/petrleocompel/unpubd:latest
```
