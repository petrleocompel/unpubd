---
layout: home

hero:
  name: unpubd
  text: Your own Dart and Flutter package registry
  tagline: A ready-made Docker image of unpub, the self-hosted private Dart Pub server, with everything it takes to deploy and run it.
  image:
    src: /logo.svg
    alt: unpubd
  actions:
    - theme: brand
      text: Quick start
      link: /quick-start
    - theme: alt
      text: Upgrade from 0.2
      link: /upgrade
    - theme: alt
      text: GitHub
      link: https://github.com/petrleocompel/unpubd

features:
  - title: One small image
    details: The server and its web client in a 30 MB image without a shell, for amd64 and arm64, running as an unprivileged user. Add MongoDB and it is a registry.
    link: /docker-image
  - title: Private when you need it
    details: User accounts with roles, personal API tokens for dart pub and CI, and a switch that makes every read require a token.
    link: /authentication
  - title: A mirror of pub.dev
    details: Packages you do not host are redirected to pub.dev, or fetched, verified and kept, so builds keep working when the upstream does not.
    link: /upstream-proxy
  - title: Made to be operated
    details: Health probes, Prometheus metrics, an audit log, webhooks, publishing policies, file or S3 storage, and a documented backup.
    link: /operations
---

## What is in here

[unpub](https://github.com/petrleocompel/unpub) is the registry: a single program that speaks the protocol of `dart pub` and `flutter pub`, keeps package metadata in MongoDB and archives on disk or in S3, and has a web interface with an administration.

**unpubd** is how you run it:

- the image `ghcr.io/petrleocompel/unpubd`, built from a pinned commit of unpub, currently **3.0.0-dev.7**;
- a [Compose file](/quick-start) that starts it with MongoDB;
- the [`unpubd` command](/cli), which sets all of that up on one machine;
- this documentation: [deployment variants](/deployment), [reverse proxies](/reverse-proxy), [every setting](/configuration) and the [upgrade from unpubd 0.2](/upgrade).

```sh
docker run -d --name unpub -p 4000:4000 -v unpub-data:/data \
  -e UNPUB_MONGO_URI=mongodb://mongo.example.com:27017/dart_pub \
  -e UNPUB_SERVER_PUBLIC_URL=https://pub.example.com \
  -e UNPUB_AUTH_ADMIN_EMAIL=you@example.com \
  -e UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters \
  ghcr.io/petrleocompel/unpubd:latest
```
