# syntax=docker/dockerfile:1

# unpub, the private Dart Pub server, as an image: the server, its web client
# and nothing else. Both come from the commit of petrleocompel/unpub that
# pubspec.yaml and pubspec.lock pin.
#
# The build stages run on the machine that builds, also for another
# architecture: Dart compiles for the target, and the web client is the same
# files everywhere.

ARG DART_VERSION=stable
ARG NODE_VERSION=22

FROM --platform=$BUILDPLATFORM dart:${DART_VERSION} AS build
ARG TARGETARCH
WORKDIR /src

# Resolve first, so that source changes reuse the dependency layer.
COPY pubspec.yaml pubspec.lock ./
RUN dart pub get --enforce-lockfile

COPY bin/unpubd_server.dart bin/
COPY lib/src/server/ lib/src/server/
RUN case "$TARGETARCH" in \
      amd64) arch=x64 ;; \
      arm64) arch=arm64 ;; \
      *) echo "unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac \
    && mkdir -p /out/app /out/data/packages /out/root/tmp \
    && chmod 1777 /out/root/tmp \
    && dart compile exe --target-os=linux --target-arch="$arch" \
         bin/unpubd_server.dart -o /out/app/unpub

# The sources of the web client, from the checkout of unpub that pub resolved.
RUN cp -R /root/.pub-cache/git/unpub-*/ui /out/ui-src

FROM --platform=$BUILDPLATFORM node:${NODE_VERSION}-alpine AS ui
WORKDIR /ui
COPY --from=build /out/ui-src/ ./
RUN --mount=type=cache,target=/root/.npm npm ci && npm run build

# /runtime holds the libraries and certificates a compiled Dart program needs,
# here those of the target architecture.
FROM dart:${DART_VERSION} AS runtime

FROM scratch
COPY --from=runtime /runtime/ /
COPY --from=build /out/app /app
# unpub spools proxied archives for S3 in /tmp, which scratch does not have.
# Copied from its parent, because COPY gives the destination a default mode.
COPY --from=build /out/root/ /
COPY --from=build --chown=65532:65532 /out/data /data
# ui.assetsDir defaults to /app/ui when it holds index.html.
COPY --from=ui /ui/dist /app/ui

WORKDIR /app
USER 65532:65532
ENV UNPUB_STORAGE_FILE_PATH=/data/packages
VOLUME /data
EXPOSE 4000
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 \
    CMD ["/app/unpub", "healthcheck"]
ENTRYPOINT ["/app/unpub"]
CMD ["serve"]
