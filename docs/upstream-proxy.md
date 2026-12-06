# Upstream proxy (pub.dev)

A registry is usually asked for more than it hosts: with `PUB_HOSTED_URL` pointing at it, every package of a project is looked up there. What happens to a package the registry does not have is decided by `upstream.mode`.

| Mode | A package that is not hosted here | Use it when |
| --- | --- | --- |
| `redirect` (default) | The client is redirected to the upstream and downloads from there. | The registry is only for your own packages. |
| `proxy` | The server fetches it, checks it, keeps a copy and serves that. | Builds have to work when pub.dev is unreachable, clients have no internet access, or you want to control what can be installed. |

A package published here always wins over an upstream package of the same name.

## Redirect

Nothing to configure. The upstream is `https://pub.dev` unless you set another:

```sh
UNPUB_UPSTREAM_URL=https://pub.dev
```

Clients need their own access to the upstream.

## Proxy

```sh
UNPUB_UPSTREAM_MODE=proxy
```

- **Metadata** is cached in MongoDB for `upstream.cacheTtl`, 10 minutes by default, then checked again.
- **Archives** are downloaded once, verified against the SHA-256 the upstream publishes, and stored next to your own packages under `upstream/`. They never expire. The first download of a version waits for the whole fetch.
- When the upstream is down, archives that are already stored keep being served. Metadata, and archives not fetched yet, answer `502`.
- Proxied packages are not listed in the web interface and their downloads are not counted.
- Client tokens are never sent to the upstream. On a [private registry](/authentication#a-private-registry) clients need their token for proxied packages too.

### Settings

| Variable | Default | Description |
| --- | --- | --- |
| `UNPUB_UPSTREAM_URL` | `https://pub.dev` | The upstream registry. No credentials in the URL. |
| `UNPUB_UPSTREAM_MODE` | `redirect` | `redirect` or `proxy`. |
| `UNPUB_UPSTREAM_CACHE_TTL` | `10m` | How long metadata is served without asking the upstream. `0` asks every time. |
| `UNPUB_UPSTREAM_ALLOWLIST` | any package | The only packages proxied, separated by commas. Others answer `404`. |
| `UNPUB_UPSTREAM_TIMEOUT` | `30s` | How long the upstream may stay silent, and how long a download waits for a free fetch slot. |
| `UNPUB_UPSTREAM_MAX_ARCHIVE_BYTES` | `268435456` (256 MiB) | The largest archive fetched. |
| `UNPUB_UPSTREAM_MAX_CONCURRENT_FETCHES` | `4` | Archives fetched at once. Other first downloads wait, then answer `503`. |
| `UNPUB_UPSTREAM_REQUIRE_SHA256` | `true` | Refuse an archive the upstream gives no hash for. |
| `UNPUB_UPSTREAM_ALLOWED_ARCHIVE_HOSTS` | none | Other hosts archives may come from, when the upstream serves them elsewhere. pub.dev needs none. |
| `UNPUB_UPSTREAM_ALLOW_PRIVATE_NETWORKS` | `false` | Allow an upstream on a private address, for an internal mirror. |
| `UNPUB_UPSTREAM_ALLOW_PUBLISH_WHEN_UNAVAILABLE` | `false` | Accept a new package name while the upstream cannot be asked whether it has it. |

### Limit what can be installed

With an allowlist, only the named packages come through, and every other name that is not hosted here does not exist:

```sh
UNPUB_UPSTREAM_MODE=proxy
UNPUB_UPSTREAM_ALLOWLIST=http,path,collection,meta
```

Set one whenever the registry is reachable by people you do not know. Without it, every package and version anyone asks for costs a fetch and stays in your storage.

### Names cannot collide

In proxy mode a name that exists upstream cannot be published here: the server asks the upstream before it accepts a new package name. While the upstream is unreachable it answers `503`, unless `upstream.allowPublishWhenUnavailable` is on. Prefix your packages (`acme_...`), and make it a rule with [`publish.allowedNamePrefixes`](/configuration#publish).

### Network access

The server connects to the upstream **directly**. The `HTTP_PROXY` and `HTTPS_PROXY` variables are not used for these requests, on purpose: the server resolves the host itself, refuses private addresses and connects to exactly the address it checked.

- The container needs outbound HTTPS to `pub.dev`. A network that only lets traffic out through a forward proxy cannot use proxy mode against pub.dev.
- An internal mirror on a private address needs `UNPUB_UPSTREAM_ALLOW_PRIVATE_NETWORKS=true`.

### Storage

Proxied archives take space for as long as you keep them. They can be removed at any time, because they are fetched again when asked for: drop the collections `upstream_cache` and `upstream_archives` together with the `upstream/` part of the package store. They do not need to be in the [backup](/operations#backup).

## Using it from a client

```sh
export PUB_HOSTED_URL=https://pub.example.com
dart pub get
```

Flutter reads the same variable. The SDK itself and its `flutter_*` engine artifacts do not come from the package registry, so they are not covered: those follow `FLUTTER_STORAGE_BASE_URL`.
