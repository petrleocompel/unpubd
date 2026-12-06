# Varianty nasazení

unpub je jeden bezstavový proces. Jeho stav žije na dvou místech:

- **MongoDB** drží metadata: balíčky, verze, uživatele, tokeny, auditní log.
- **Úložiště balíčků** drží archivy: adresář, nebo S3 bucket.

Každá varianta níže je jiná odpověď na otázku, kde tyhle dvě věci jsou.

| Varianta | MongoDB | Archivy | Hodí se pro |
| --- | --- | --- | --- |
| [Compose](#compose-with-mongodb) | přibalený kontejner | Docker volume | jeden stroj, obvyklý případ |
| [Příkaz `unpubd`](#the-unpubd-command) | přibalený kontejner | Docker volume | totéž, nastavené za vás |
| [Externí MongoDB](#an-existing-mongodb) | vaše | Docker volume nebo adresář hostitele | databázi, kterou už provozujete |
| [Úložiště S3](#s3-storage) | libovolná | S3 bucket | žádný lokální stav, více instancí |
| [Kubernetes](#kubernetes) | vaše | volume claim nebo S3 | clustery |

Ať zvolíte cokoli, klienti z jiných strojů potřebují HTTPS: viz [Reverzní proxy a TLS](/cs/reverse-proxy).

## Compose s MongoDB {#compose-with-mongodb}

[Rychlý start](/cs/quick-start) v plné podobě. Soubor je [`docker-compose.yaml`](https://github.com/petrleocompel/unpubd/blob/main/docker-compose.yaml) v repozitáři a všechno, co byste měnili, je proměnná v `.env`:

| Proměnná | Výchozí | Co nastavuje |
| --- | --- | --- |
| `MONGO_PASSWORD` | povinná | Heslo uživatele `root` v MongoDB. Písmena a číslice. |
| `UNPUBD_TAG` | `latest` | Tag image unpubd. V produkci ho připněte. |
| `MONGO_TAG` | `7` | Tag image `mongo`. |
| `HOST_PORT` | `4000` | Port na hostiteli. |
| `HOST_ADDRESS` | `0.0.0.0` | Adresa na hostiteli. `127.0.0.1`, když je jediným klientem reverzní proxy na stejném stroji. |
| `UNPUB_MONGO_URI` | přibalená MongoDB, databáze `dart_pub` | Nastavte pro jinou databázi. |
| `UNPUB_SERVER_PUBLIC_URL` | `http://localhost:<HOST_PORT>` | Jak registru říkají klienti. |
| `UNPUB_AUTH_READ_ACCESS` | `public` | `authenticated` pro soukromý registr. |
| jakákoli další `UNPUB_*` | | Předá se serveru tak, jak je. |

Produkční `.env` vypadá třeba takto:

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

MongoDB není publikovaná na hostitele: dostane se k ní jen služba `unpub`, přes síť projektu. Data jsou ve volumes `unpubd_mongodata` a `unpubd_packages`.

::: warning Verze MongoDB
MongoDB umí upgradovat jen o jedno hlavní vydání najednou. Nezvedejte `MONGO_TAG` přes několik vydání v jednom kroku (5 → 7): projděte každé zvlášť podle poznámek k upgradu MongoDB. Samotný unpub funguje s MongoDB 3.6 a novější, takže není kam spěchat.
:::

## Příkaz `unpubd` {#the-unpubd-command}

Stejné Compose nastavení, zapsané a spuštěné za vás v `~/.unpubd`:

```sh
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install
unpubd up --detach
```

Viz [Příkaz unpubd](/cs/cli).

## Existující MongoDB {#an-existing-mongodb}

Spusťte jen server a nasměrujte ho na svou databázi. Jméno databáze je součástí URI.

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

- Fungují i URI `mongodb+srv://`, jaké dává MongoDB Atlas.
- Speciální znaky ve jméně nebo hesle musí být percent-encoded (`@` je `%40`, `/` je `%2F`).
- Uživatel potřebuje na dané databázi role `readWrite` a `dbAdmin`: server si při startu vytváří kolekce a indexy.
- Adresář na hostiteli musí patřit uživateli `65532`: `sudo chown -R 65532:65532 /srv/unpub/packages`.

Po ztrátě spojení s MongoDB se server znovu nepřipojí. `/readyz` pak odpovídá `503` a kontejner přejde do stavu `unhealthy`: restartujte ho, nebo to nechte na orchestrátoru.

## Úložiště S3 {#s3-storage}

S archivy v bucketu kontejner nedrží na disku nic, takže nepotřebuje volume a může běžet ve více kopiích.

```sh
UNPUB_STORAGE_TYPE=s3
UNPUB_STORAGE_S3_BUCKET=my-packages
UNPUB_STORAGE_S3_REGION=eu-central-1
UNPUB_STORAGE_S3_ACCESS_KEY=AKIA...
UNPUB_STORAGE_S3_SECRET_KEY=...
```

Bez těchto dvou klíčů se přihlašovací údaje berou ze standardních proměnných `AWS_ACCESS_KEY_ID` a `AWS_SECRET_ACCESS_KEY`, nebo z role ECS tasku.

Pro službu kompatibilní s S3, jako MinIO, Ceph nebo Garage, uveďte hostitele a obvykle přepněte na adresování path-style:

```sh
UNPUB_STORAGE_TYPE=s3
UNPUB_STORAGE_S3_BUCKET=unpub
UNPUB_STORAGE_S3_REGION=us-east-1
UNPUB_STORAGE_S3_ENDPOINT=minio.example.com   # jméno hostitele, bez schématu
UNPUB_STORAGE_S3_PORT=9000
UNPUB_STORAGE_S3_USE_SSL=true
UNPUB_STORAGE_S3_PATH_STYLE=true
UNPUB_STORAGE_S3_ACCESS_KEY=...
UNPUB_STORAGE_S3_SECRET_KEY=...
```

Bucket musí existovat. V [režimu proxy](/cs/upstream-proxy) si server každý stahovaný archiv nejdřív odloží do `/tmp` a teprve pak ho nahraje, takže `/tmp` potřebuje místo na největší archiv.

## Kubernetes {#kubernetes}

Deployment s nastavením v Secretu, HTTP probes a uživatelem a skupinou, pod kterými image běží. Tenhle drží archivy na volume claimu, proto jedna replika a `Recreate`. S úložištěm S3 volume vypusťte a škálujte.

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
    # ingress-nginx: pustí uploady až do 100 MiB.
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

Příkazy se v podu spouštějí stejně jako v kontejneru:

```sh
kubectl exec deploy/unpub -- /app/unpub admin create-token --email you@example.com --name laptop
```

Při ukončování přestane server přijímat spojení a až 30 sekund dokončuje rozpracované požadavky, což odpovídá výchozí grace period Kubernetes.

## Více instancí

Jeden registr může obsluhovat libovolný počet instancí, pokud sdílejí **obojí**, MongoDB i úložiště balíčků, což v praxi znamená [úložiště S3](#s3-storage) nebo sdílený souborový systém. Publikování, upstream proxy, úklid úložiště i doručování webhooků se koordinují přes MongoDB, takže mohou běžet souběžně.

Dvě věci se drží v každém procesu zvlášť:

- limit přihlášení: každá instance počítá neúspěšné pokusy sama, takže skutečný limit se násobí počtem instancí;
- stránka, která jednou ukáže nový token nebo tajemství webhooku. Za load balancerem bez sticky sessions může dopadnout na jinou instanci, která ho ukázat neumí: vytvořte tajemství znovu.

## Nastavení ze souboru

Všechno lze nastavit i v YAML souboru. Připojte ho jako `/app/unpub.yaml`:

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
      # Tajné hodnoty je lepší do souboru nedávat.
      UNPUB_MONGO_URI: ${UNPUB_MONGO_URI}
```

Proměnné prostředí mají před souborem přednost. Komentovaný příklad všech klíčů je [`unpub.example.yaml`](https://github.com/petrleocompel/unpub/blob/master/unpub.example.yaml) v repozitáři unpub.
