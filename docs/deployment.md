# Deployment variants

unpub is one stateless process. Its state lives in two places:

- **MongoDB** holds the metadata: packages, versions, users, tokens, the audit log.
- **The package store** holds the archives: a directory, or an S3 bucket.

Every variant below is a different answer to where those two live.

| Variant | MongoDB | Archives | Good for |
| --- | --- | --- | --- |
| [Compose](#compose-with-mongodb) | bundled container | Docker volume | one machine, the usual case |
| [The `unpubd` command](#the-unpubd-command) | bundled container | Docker volume | the same, set up for you |
| [External MongoDB](#an-existing-mongodb) | yours | Docker volume or host directory | a database you already run |
| [S3 storage](#s3-storage) | any | S3 bucket | no local state, several instances |
| [Kubernetes](#kubernetes) | yours | volume claim or S3 | clusters |

Whichever you choose, clients other than the machine itself need HTTPS: see [Reverse proxy and TLS](/reverse-proxy).

## Compose with MongoDB

The [quick start](/quick-start) in full. The file is [`docker-compose.yaml`](https://github.com/petrleocompel/unpubd/blob/main/docker-compose.yaml) in the repository, and everything you would change is a variable in `.env`:

| Variable | Default | What it sets |
| --- | --- | --- |
| `MONGO_PASSWORD` | required | The password of the `root` user of MongoDB. Letters and digits. |
| `UNPUBD_TAG` | `latest` | The tag of the unpubd image. Pin it in production. |
| `MONGO_TAG` | `7` | The tag of the `mongo` image. |
| `HOST_PORT` | `4000` | The port on the host. |
| `HOST_ADDRESS` | `0.0.0.0` | The address on the host. `127.0.0.1` when a reverse proxy on the same host is the only client. |
| `UNPUB_MONGO_URI` | the bundled MongoDB, database `dart_pub` | Set it to use another database. |
| `UNPUB_SERVER_PUBLIC_URL` | `http://localhost:<HOST_PORT>` | What clients call the registry. |
| `UNPUB_AUTH_READ_ACCESS` | `public` | `authenticated` for a private registry. |
| any other `UNPUB_*` | | Passed to the server as it is. |

A production `.env` looks like this:

```sh
UNPUBD_TAG=sha-0123abc
MONGO_PASSWORD=6f1c0e...
HOST_ADDRESS=127.0.0.1
UNPUB_SERVER_PUBLIC_URL=https://pub.example.com
UNPUB_SERVER_TRUST_FORWARDED_FOR=true
UNPUB_AUTH_READ_ACCESS=authenticated
UNPUB_AUTH_ADMIN_EMAIL=you@example.com
UNPUB_AUTH_ADMIN_PASSWORD=...
```

MongoDB is not published to the host: only the `unpub` service reaches it, over the network of the project. The data is in the volumes `unpubd_mongodata` and `unpubd_packages`.

::: warning MongoDB versions
MongoDB only upgrades one major release at a time. Do not raise `MONGO_TAG` across several releases in one step (5 → 7): go through each one, following the MongoDB upgrade notes. unpub itself works with MongoDB 3.6 and later, so there is no need to hurry.
:::

## The `unpubd` command

The same Compose setup, written and run for you in `~/.unpubd`:

```sh
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install
unpubd up --detach
```

See [The unpubd command](/cli).

## An existing MongoDB

Run only the server and point it at your database. The database name is part of the URI.

```yaml
services:
  unpub:
    image: ghcr.io/petrleocompel/unpubd:latest
    restart: unless-stopped
    ports:
      - "127.0.0.1:4000:4000"
    environment:
      UNPUB_MONGO_URI: mongodb://unpub:secret@db1.example.com:27017,db2.example.com:27017/dart_pub?replicaSet=rs0&authSource=admin
      UNPUB_SERVER_PUBLIC_URL: https://pub.example.com
      UNPUB_AUTH_ADMIN_EMAIL: you@example.com
      UNPUB_AUTH_ADMIN_PASSWORD: ${UNPUB_AUTH_ADMIN_PASSWORD}
    volumes:
      - /srv/unpub/packages:/data/packages
```

- `mongodb+srv://` URIs, as MongoDB Atlas gives them, work as well.
- Special characters in the user name or password must be percent-encoded (`@` is `%40`, `/` is `%2F`).
- The user needs `readWrite` and `dbAdmin` on that database: the server creates its collections and indexes at startup.
- The host directory has to belong to user `65532`: `sudo chown -R 65532:65532 /srv/unpub/packages`.

The server does not reconnect after losing MongoDB. `/readyz` then answers `503` and the container turns `unhealthy`: restart it, or let your orchestrator do so.

## S3 storage

With archives in a bucket the container keeps nothing on disk, so it needs no volume and can run in several copies.

```sh
UNPUB_STORAGE_TYPE=s3
UNPUB_STORAGE_S3_BUCKET=my-packages
UNPUB_STORAGE_S3_REGION=eu-central-1
UNPUB_STORAGE_S3_ACCESS_KEY=AKIA...
UNPUB_STORAGE_S3_SECRET_KEY=...
```

Without the two keys, the credentials come from the standard `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` variables, or from the ECS task role.

For an S3-compatible service such as MinIO, Ceph or Garage, name the host and usually switch to path-style addressing:

```sh
UNPUB_STORAGE_TYPE=s3
UNPUB_STORAGE_S3_BUCKET=unpub
UNPUB_STORAGE_S3_REGION=us-east-1
UNPUB_STORAGE_S3_ENDPOINT=minio.example.com   # a host name, no scheme
UNPUB_STORAGE_S3_PORT=9000
UNPUB_STORAGE_S3_USE_SSL=true
UNPUB_STORAGE_S3_PATH_STYLE=true
UNPUB_STORAGE_S3_ACCESS_KEY=...
UNPUB_STORAGE_S3_SECRET_KEY=...
```

The bucket has to exist. In [proxy mode](/upstream-proxy) the server spools each archive it fetches in `/tmp` before uploading it, so `/tmp` needs room for the largest archive.

## Kubernetes

A Deployment with the settings in a Secret, the HTTP probes, and the user and group the image runs as. This one keeps archives on a volume claim, hence one replica and `Recreate`. With S3 storage, drop the volume and scale it.

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: unpub
stringData:
  UNPUB_MONGO_URI: mongodb://unpub:secret@mongodb.database.svc:27017/dart_pub?authSource=admin
  UNPUB_AUTH_ADMIN_EMAIL: you@example.com
  UNPUB_AUTH_ADMIN_PASSWORD: at-least-8-characters
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: unpub-packages
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 20Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: unpub
spec:
  replicas: 1
  strategy:
    type: Recreate
  selector:
    matchLabels: {app: unpub}
  template:
    metadata:
      labels: {app: unpub}
    spec:
      enableServiceLinks: false
      securityContext:
        runAsNonRoot: true
        runAsUser: 65532
        runAsGroup: 65532
        fsGroup: 65532
      containers:
        - name: unpub
          image: ghcr.io/petrleocompel/unpubd:latest
          ports:
            - {name: http, containerPort: 4000}
          envFrom:
            - secretRef: {name: unpub}
          env:
            - {name: UNPUB_SERVER_PUBLIC_URL, value: "https://pub.example.com"}
            - {name: UNPUB_SERVER_TRUST_FORWARDED_FOR, value: "true"}
            - {name: UNPUB_LOGGING_FORMAT, value: json}
          livenessProbe:
            httpGet: {path: /healthz, port: http}
          readinessProbe:
            httpGet: {path: /readyz, port: http}
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities: {drop: [ALL]}
          volumeMounts:
            - {name: packages, mountPath: /data/packages}
            - {name: tmp, mountPath: /tmp}
      volumes:
        - name: packages
          persistentVolumeClaim: {claimName: unpub-packages}
        - name: tmp
          emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: unpub
spec:
  selector: {app: unpub}
  ports:
    - {name: http, port: 80, targetPort: http}
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: unpub
  annotations:
    # ingress-nginx: let uploads of up to 100 MiB through.
    nginx.ingress.kubernetes.io/proxy-body-size: 100m
spec:
  tls:
    - hosts: [pub.example.com]
      secretName: unpub-tls
  rules:
    - host: pub.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service: {name: unpub, port: {name: http}}
```

Run commands in the pod the same way as in a container:

```sh
kubectl exec deploy/unpub -- /app/unpub admin create-token --email you@example.com --name laptop
```

On shutdown the server stops accepting connections and finishes the requests in flight for up to 30 seconds, which is the default grace period of Kubernetes.

## Several instances

Any number of instances can serve one registry when they share **both** MongoDB and the package store, which in practice means [S3 storage](#s3-storage) or a shared file system. Publishing, the upstream proxy, the clean-up of the store and webhook deliveries are coordinated through MongoDB, so they are safe to run in parallel.

Two things are kept per process:

- the login limit: each instance counts failed logins on its own, so the effective limit is multiplied by the number of instances;
- the page that shows a new token or webhook secret once. Behind a load balancer without sticky sessions it can land on another instance, which cannot show it: create the secret again.

## Settings from a file

Everything can also be configured in a YAML file. Mount it as `/app/unpub.yaml`:

```yaml
# unpub.yaml
server:
  publicUrl: https://pub.example.com
  trustForwardedFor: true
auth:
  readAccess: authenticated
upstream:
  mode: proxy
publish:
  allowedNamePrefixes: [acme_]
```

```yaml
services:
  unpub:
    image: ghcr.io/petrleocompel/unpubd:latest
    volumes:
      - ./unpub.yaml:/app/unpub.yaml:ro
      - packages:/data/packages
    environment:
      # Secrets are better kept out of the file.
      UNPUB_MONGO_URI: ${UNPUB_MONGO_URI}
```

Environment variables win over the file. A commented example of every key is [`unpub.example.yaml`](https://github.com/petrleocompel/unpub/blob/master/unpub.example.yaml) in the unpub repository.
