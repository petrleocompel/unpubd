# Users and tokens

unpub has its own user accounts. There is no external login: a person logs in to the web interface with an email and a password, and tools authenticate with personal tokens.

## Roles

| Role | May |
| --- | --- |
| `admin` | Everything: manage users, publish to any package, manage uploaders, retract, discontinue, delete and transfer packages, manage webhooks, read the audit log and the settings. |
| `publisher` | Publish new packages, publish to the packages whose `uploaders` list holds their email, and manage the uploaders, retraction and discontinued state of those. |
| `reader` | Read, and look after their own account: change the password, manage their own `read` tokens. Matters on a [private registry](#a-private-registry). |

The uploaders of a package are email addresses, compared with the email of the user ignoring case. A package without uploaders can only be changed by an administrator.

## The first administrator

Set these before the first start:

```sh
UNPUB_AUTH_ADMIN_EMAIL=you@example.com
UNPUB_AUTH_ADMIN_PASSWORD=at-least-8-characters
```

The server creates this administrator when it starts **with no users at all**. Once any user exists the two variables are ignored, and the server logs that. You can remove them afterwards.

## Managing users

In the web interface, administrators manage users under **Admin → Users**. From the command line, `unpub admin` does the same without needing a login, which also makes it the way back in when you are locked out:

```sh
# With the Compose file of the quick start. "unpubd admin ..." does the same
# for an installation made with the unpubd command.
docker compose exec unpub /app/unpub admin <command>
```

| Command | What it does |
| --- | --- |
| `create-user --email <address> --role <role> [--display-name <name>] [--password-stdin]` | Create a user. Without a password it is a placeholder that cannot log in. |
| `set-password --email <address> [--password-stdin]` | Set a password, asking for it on a terminal. Ends the sessions of that user. |
| `set-role --email <address> --role <role>` | Change the role. |
| `disable --email <address>`, `enable --email <address>` | Disable or re-enable a user. A disabled user's tokens and sessions stop working. |
| `list-users` | List the users. |
| `create-token --email <address> --name <label> [--scopes read,publish] [--expires-in 90d]` | Print a new token secret. |

To pass a password without it showing up in the process list:

```sh
printf '%s' "$PASSWORD" | docker compose exec -T unpub /app/unpub \
  admin create-user --email dev@example.com --role publisher --password-stdin
```

The last enabled administrator cannot be demoted or disabled.

## Personal tokens

A token belongs to a user and can do what that user can, narrowed by its scopes:

| Scope | Allows |
| --- | --- |
| `read` | Reading packages. |
| `publish` | Publishing and every other change to packages. |

A scope never widens a role: a `read` token cannot change anything even for an administrator, and a `reader` can only create `read` tokens.

Users create and revoke their own tokens under **Account** in the web interface. Lifetimes are written `30d`, `12h`, `1y`, or `never`. The secret is shown once, and only its hash is stored.

```sh
docker compose exec unpub /app/unpub admin create-token \
  --email ci@example.com --name github-actions --scopes read --expires-in 1y
```

Tokens cannot manage users, set passwords or change roles, whatever their scopes. That needs a password login or `unpub admin`.

## A private registry

By default anyone who can reach the server can read from it, and only changes need a token. To require a token or a login for every read:

```sh
UNPUB_AUTH_READ_ACCESS=authenticated
```

Then:

- `dart pub get` needs a token, added once with `dart pub token add`;
- a browser is sent to the login page;
- the health probes `/healthz` and `/readyz` stay open, and `/metrics` follows [its own rule](/operations#metrics);
- badges need a token, so they stop working in public pages.

Give people who only consume packages the role `reader`.

::: warning Coming from unpubd 0.2
unpubd 0.2 asked for a token on every request. The image keeps such a registry private when it finds the old variables, but once you move to the new ones you have to set `UNPUB_AUTH_READ_ACCESS=authenticated` yourself. See the [upgrade guide](/upgrade).
:::

## Static tokens (deprecated)

Two settings from earlier versions still work and log a warning at startup:

| Variable | Acts as |
| --- | --- |
| `UNPUB_AUTH_BOOTSTRAP_TOKEN` | An administrator with the email `UNPUB_AUTH_BOOTSTRAP_EMAIL` (`admin@localhost` by default), which is also recorded as the uploader of what it publishes. |
| `UNPUB_AUTH_READ_TOKENS` | Readers. Several tokens separated by commas. |

They may only contain the characters `a-z A-Z 0-9 . _ ~ + / = -`. Use them to get through an upgrade, then replace them with personal tokens, which can be revoked one by one and show up in the audit log by name.

## Login protection

After 10 failed logins within 15 minutes, for one email or one client address, login answers `429` until the window has passed. Behind a reverse proxy the server only sees the address of the proxy unless you set [`UNPUB_SERVER_TRUST_FORWARDED_FOR=true`](/reverse-proxy), and one person's typos would then lock out everyone. Sessions last 24 hours.
