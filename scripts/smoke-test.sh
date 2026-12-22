#!/usr/bin/env bash
# Start the image with the production restrictions and check login, a >10 MB upload in chunks,
# download, delete and that the command runner is off. Usage: scripts/smoke-test.sh <image> [db-volume]
# With a db volume, it must already contain a database with the user below.
set -euo pipefail

image="${1:?usage: smoke-test.sh <image> [db-volume]}"
user=smoke
password=smoke-test-password
name="fb-smoke-$$"
db="${2:-$name-db}"
srv="$name-srv"
work="$(mktemp -d)"

cleanup() {
  docker rm -f "$name" >/dev/null 2>&1 || true
  docker volume rm "$srv" >/dev/null 2>&1 || true
  [[ "$db" != "$name-db" ]] || docker volume rm "$db" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

# A named volume starts with the ownership of the image directory (1000:1000).
if [[ $# -lt 2 ]]; then
  docker run --rm -v "$db:/database" "$image" config init >/dev/null
  docker run --rm -v "$db:/database" "$image" users add "$user" "$password" --perm.admin >/dev/null
fi

docker run -d --name "$name" --user 1000:1000 --read-only --tmpfs /tmp --cap-drop ALL \
  --security-opt no-new-privileges:true --memory 512m -p 127.0.0.1::8080 \
  -v "$db:/database" -v "$srv:/srv" "$image" >/dev/null

for _ in $(seq 30); do
  health="$(docker inspect --format '{{.State.Health.Status}}' "$name")"
  [[ "$health" != healthy ]] || break
  sleep 1
done
if [[ "$health" != healthy ]]; then
  docker logs "$name"
  echo "not healthy: $health" >&2
  exit 1
fi

base="http://$(docker port "$name" 8080/tcp)"
token="$(curl -fsS "$base/api/login" -H 'Content-Type: application/json' \
  -d "{\"username\":\"$user\",\"password\":\"$password\",\"recaptcha\":\"\"}")"
auth=(-H "X-Auth: $token")

# Two TUS chunks, the way the web client uploads.
size=$((15 * 1024 * 1024))
first=$((10 * 1024 * 1024))
head -c "$size" /dev/urandom > "$work/in"
head -c "$first" "$work/in" > "$work/1"
tail -c "$((size - first))" "$work/in" > "$work/2"
curl -fsS "${auth[@]}" -X POST -H "Upload-Length: $size" "$base/api/tus/big.bin?override=false" >/dev/null
offset=0
for part in 1 2; do
  curl -fsS "${auth[@]}" -X PATCH -H "Upload-Offset: $offset" \
    -H 'Content-Type: application/offset+octet-stream' --data-binary "@$work/$part" "$base/api/tus/big.bin"
  offset="$first"
done
curl -fsS "${auth[@]}" "$base/api/raw/big.bin" -o "$work/out"
cmp "$work/in" "$work/out"

owner="$(docker exec "$name" stat -c '%u:%g' /srv/big.bin)"
[[ "$owner" == 1000:1000 ]] || { echo "unexpected owner $owner" >&2; exit 1; }

curl -fsS "${auth[@]}" -X DELETE "$base/api/resources/big.bin"
code="$(curl -sS "${auth[@]}" -o /dev/null -w '%{http_code}' "$base/api/raw/big.bin")"
[[ "$code" == 404 ]] || { echo "file not deleted: HTTP $code" >&2; exit 1; }

if docker logs "$name" 2>&1 | grep -q 'Command Runner feature enabled'; then
  echo "command runner is enabled" >&2
  exit 1
fi
echo "smoke test passed"
