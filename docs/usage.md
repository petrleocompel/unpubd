# Using the registry

Everything here uses the standard `dart pub` and `flutter pub` commands. `flutter pub` takes the same arguments and reads the same tokens.

In the examples the registry is `https://pub.example.com`. It is the value of [`UNPUB_SERVER_PUBLIC_URL`](/configuration#server), and it has to be written the same way everywhere.

## Authenticate

```sh
dart pub token add https://pub.example.com
```

Paste the secret of a [personal token](/authentication#personal-tokens). The client stores it and sends it with every request to that URL. To take it from a variable instead of the prompt, which is what CI needs:

```sh
dart pub token add https://pub.example.com --env-var UNPUB_TOKEN
```

The client then reads `UNPUB_TOKEN` whenever it talks to the registry. `dart pub token list` shows what is stored, `dart pub token remove https://pub.example.com` forgets it.

::: tip HTTPS
Dart sends tokens only over HTTPS. The one exception is `localhost`, which is why the [quick start](/quick-start) works without TLS.
:::

When reads are public, which is the default, a token is only needed to publish.

## Publish a package

In the `pubspec.yaml` of the package:

```yaml
name: my_package
version: 1.0.0
publish_to: https://pub.example.com
```

```sh
dart pub publish
```

The first publish of a name creates the package and makes you its uploader. Later versions can be published by its uploaders and by administrators. What a publish may contain is decided by the [publishing policies](/configuration#publish).

Package names must match `[a-z_][a-z0-9_]*` and have at most 64 characters, and versions must be semantic versions.

## Depend on a package

Name the registry for each package that comes from it:

```yaml
dependencies:
  my_package:
    hosted: https://pub.example.com
    version: ^1.0.0
```

Everything else still comes from pub.dev. This is the explicit way, and it works for every developer and CI job without any setup besides the token.

### Or make it the default registry

```sh
export PUB_HOSTED_URL=https://pub.example.com
dart pub get
```

Every package without a `hosted` URL is then asked from your registry. It answers for the packages it hosts, and for the others it sends the client on to pub.dev, or fetches them itself in [proxy mode](/upstream-proxy). Use this when you want all traffic to go through your server.

## In CI

```yaml
# GitHub Actions
- uses: dart-lang/setup-dart@v1
- run: dart pub token add https://pub.example.com --env-var UNPUB_TOKEN
- run: dart pub get
  env:
    UNPUB_TOKEN: ${{ secrets.UNPUB_TOKEN }}
```

Give CI a token of its own, with the `read` scope only if it does not publish, and an expiry. See [personal tokens](/authentication#personal-tokens).

## Retract, discontinue, delete

| What | Who | How |
| --- | --- | --- |
| Retract a version: it stays downloadable, new resolutions avoid it | uploaders within 7 days of publishing, administrators any time | the web interface, or `POST /api/packages/<name>/versions/<version>/retract` (and `/unretract`) |
| Mark a package discontinued, optionally naming a replacement | uploaders, administrators | the web interface, or `PUT /api/packages/<name>/discontinue` |
| Add or remove uploaders | uploaders, administrators | the web interface, or `POST /api/packages/<name>/uploaders` and `DELETE /api/packages/<name>/uploaders/<email>` |
| Delete a version or a package, transfer ownership | administrators | **Admin → Packages** in the web interface |

Prefer retracting over deleting: a deleted version can be published again with other contents, and clients that locked the old hash then fail.

These calls need a token with the `publish` scope. The full HTTP API is described by the OpenAPI document every server serves at `/webapi/openapi.yaml`.

## Badges

| URL | Shows |
| --- | --- |
| `/badge/v/<package>` | the latest version |
| `/badge/d/<package>` | the download count |

On a private registry badges need a token too, so they do not work in a public README.
