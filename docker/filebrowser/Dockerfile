# Wrapper around the upstream filebrowser image.
#
# Why wrap it: the infra-ansible executor only runs images carrying a cosign signature whose OIDC
# identity matches THIS repo's ci.yml. The config is baked in, so it is signed and versioned too.
#
# Upstream was archived on 2026-08-31 and v2.63.23 is its last release: there will be no more
# security fixes.
FROM docker.io/filebrowser/filebrowser:v2.63.23@sha256:a469ea076d4a1b4b1d86a41d130f2f536cd9da996a2b1fb39c0d7635f9d89b9a

# The entrypoint, the user (1000:1000) and the health check come from the base image. Both the
# entrypoint and the health check read this path.
COPY filebrowser.json /config/settings.json

LABEL org.opencontainers.image.source="https://github.com/uye-ltd/filebrowser-setup" \
      org.opencontainers.image.title="uye-filebrowser" \
      org.opencontainers.image.description="filebrowser for UYE infra, deployed by the infra-ansible executor"
