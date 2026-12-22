# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Purpose

Builds and signs `ghcr.io/uye-ltd/filebrowser`, a wrapper around the archived upstream
[filebrowser](https://filebrowser.org) image. The `uye-deploy` executor from `infra-ansible` deploys it.
See `README.md` for configuration and local runs.

## Commands

```bash
docker build -t uye-filebrowser:local docker/filebrowser
scripts/smoke-test.sh uye-filebrowser:local
```

## Rules

- Merging to `main` is a production deploy: CI publishes and signs `latest`, and the executor picks it up.
- The executor trusts the identity of `.github/workflows/ci.yml` on `main`. Renaming the workflow, the
  repository or the image breaks deploys until `infra-ansible` changes too.
- The production manifest is `roles/uye_deploy/files/compose/filebrowser.yml` in `infra-ansible`.
  `docker-compose.yaml` here is for local runs only. The container port (8080), `/database`, `/srv` and
  UID 1000 are the contract between them.
- `signup`, `minimumPasswordLength` and `branding` in `filebrowser.json` have no effect; they live in the
  database.
- The executor rolls back images, not the database. Before changing the filebrowser version, check the
  migration with a copy: `scripts/smoke-test.sh <image> <volume with an old database>`.
- The repository is public: no server addresses, credentials or host details.
