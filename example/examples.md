# Run a registry on this machine

```sh
dart pub global activate --source git https://github.com/petrleocompel/unpubd.git
unpubd install
unpubd up --detach
unpubd doctor
```

# Create a token and give it to dart pub

```sh
unpubd admin create-token --email you@example.com --name laptop
dart pub token add http://localhost:4000
```

# Publish a package

In its `pubspec.yaml`:

```yaml
publish_to: http://localhost:4000
```

```sh
dart pub publish
```

# Resolve every package through the registry

```sh
unpub get      # dart pub get
funpub get     # flutter pub get
```

Without the installer, with Docker Compose only:
<https://petrleocompel.github.io/unpubd/quick-start>
