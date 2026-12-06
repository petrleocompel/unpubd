/// The Compose file `unpubd install` writes to the settings directory.
///
/// The same text as `docker-compose.yaml` in the root of the repository: a
/// test compares the two. Change that file, then copy it here.
const composeFile = r'''
# unpub with MongoDB.
#
# Put the settings in an .env file next to this one. The least it needs:
#
#   MONGO_PASSWORD=...               # openssl rand -hex 24
#   UNPUB_AUTH_ADMIN_EMAIL=you@example.com
#   UNPUB_AUTH_ADMIN_PASSWORD=...    # at least 8 characters
#   UNPUB_SERVER_PUBLIC_URL=https://pub.example.com
#
# Every UNPUB_* variable in .env reaches the server. They are all listed on
# https://petrleocompel.github.io/unpubd/configuration
name: unpubd

services:
  unpub:
    image: ghcr.io/petrleocompel/unpubd:${UNPUBD_TAG:-latest}
    restart: unless-stopped
    depends_on:
      mongo:
        condition: service_healthy
    ports:
      # HOST_ADDRESS=127.0.0.1 keeps the port to a reverse proxy on this host.
      - "${HOST_ADDRESS:-0.0.0.0}:${HOST_PORT:-4000}:4000"
    env_file:
      - path: .env
        required: false
    environment:
      UNPUB_MONGO_URI: ${UNPUB_MONGO_URI:-mongodb://root:${MONGO_PASSWORD:?set MONGO_PASSWORD in .env}@mongo:27017/dart_pub?authSource=admin}
      UNPUB_SERVER_PUBLIC_URL: ${UNPUB_SERVER_PUBLIC_URL:-http://localhost:${HOST_PORT:-4000}}
      UNPUB_AUTH_READ_ACCESS: ${UNPUB_AUTH_READ_ACCESS:-public}
    volumes:
      - packages:/data/packages

  mongo:
    image: mongo:${MONGO_TAG:-7}
    restart: unless-stopped
    environment:
      MONGO_INITDB_ROOT_USERNAME: root
      MONGO_INITDB_ROOT_PASSWORD: ${MONGO_PASSWORD:?set MONGO_PASSWORD in .env}
    volumes:
      - mongodata:/data/db
    healthcheck:
      test: ["CMD", "mongosh", "--quiet", "--eval", "db.adminCommand('ping').ok"]
      interval: 5s
      timeout: 5s
      retries: 12

volumes:
  packages:
  mongodata:
''';
