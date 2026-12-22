# filebrowser-setup

Signed [filebrowser](https://filebrowser.org) image for UYE infrastructure.

This repository builds and signs `ghcr.io/uye-ltd/filebrowser`. The release executor in the private
`infra-ansible` repository verifies the signature, deploys the image and rolls it back when its health
check fails. Nothing here connects to a server.

> **Upstream is archived.** filebrowser gets no releases or security fixes after v2.63.23, and that
> version has [known unfixed vulnerabilities](https://github.com/filebrowser/filebrowser/security/advisories).
> Do not expose it to the internet.

## Contents

- `docker/filebrowser/Dockerfile`: the upstream image, pinned by digest, with our config baked in.
- `docker/filebrowser/filebrowser.json`: server settings.
- `scripts/smoke-test.sh`: login, chunked upload, download and delete under the production restrictions.
- `docker-compose.yaml`: local runs only.

## Release

A push to `main` runs the smoke test, publishes the image as `latest` and as the commit SHA, and signs it
with cosign. **Merging to `main` is a production deploy.** Pull requests only build and test.

## Configuration

Settings come from two places:

- `filebrowser.json`: port, address, database path, root, log, `disableExec` and other
  [server options](https://github.com/filebrowser/filebrowser/blob/v2.63.23/cmd/root.go).
- The database: users, permissions, `signup`, `minimumPasswordLength`, `branding`, authentication
  method. Change them in the web UI or with `filebrowser config set`. filebrowser silently ignores
  these keys in `filebrowser.json`.

The container needs two mounts writable by UID 1000: `/database` and `/srv`. Create the database before
the first start (see below), otherwise filebrowser creates a user `admin` with a random password and
prints it to the log.

A reverse proxy in front must accept request bodies over 10 MB, the size of an upload chunk
(`client_max_body_size` in nginx, 1 MB by default).

## Local run

```bash
cp .env.example .env   # set FB_ROOT_PATH
mkdir -p fb-database
docker compose build
docker compose run --rm filebrowser config init
docker compose run --rm filebrowser users add admin '<password, 12+ characters>' --perm.admin
docker compose up -d --wait
```

Run the smoke test:

```bash
docker build -t uye-filebrowser:local docker/filebrowser
scripts/smoke-test.sh uye-filebrowser:local
```
