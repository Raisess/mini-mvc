#! /usr/bin/env sh

printf "Select your container application manager [podman/docker]: "
read -r CAM

if [ "$CAM" != "podman" ] && [ "$CAM" != "docker" ]; then
  printf '%s\n' "Container application manager must be podman or docker." >&2
  exit 1
fi

printf "Select your port number, e.g. 8080: "
read -r PORT

case "$PORT" in
  ''|*[!0-9]*)
    printf '%s\n' "Port must contain only numbers." >&2
    exit 1
    ;;
esac

if [ "$PORT" -lt 1 ] || [ "$PORT" -gt 65535 ]; then
  printf '%s\n' "Port must be between 1 and 65535." >&2
  exit 1
fi

NAME="$(basename "$PWD")"

if $CAM ps -a --format '{{.Names}}' | grep -qx "$NAME"; then
  printf '%s\n' "Container '$NAME' already exists, remove it first: $CAM rm -f $NAME" >&2
  printf '%s\n' "Its database is kept in the image, commit it before removing: $CAM commit $NAME $NAME:dev" >&2
  exit 1
fi

$CAM build -t "$NAME:dev" .

# @NOTE: src and public are mounted so file changes are visible without a rebuild
# @NOTE: watchfiles restarts the server on change, __pycache__ and static are ignored
$CAM run -d \
  --hostname $NAME.local \
  --name "$NAME" \
  --env-file ./.env \
  -p "${PORT}:8080/tcp" \
  -v "$PWD/src:/usr/src/app/src:rw" \
  -v "$PWD/public:/usr/src/app/public:rw" \
  "$NAME:dev" \
  sh -c 'command -v watchfiles >/dev/null 2>&1 || pip install --no-cache-dir -q watchfiles; exec watchfiles --ignore-paths __pycache__,public/static "python ./src/wsgi.py 8080 0.0.0.0" src public'

printf '%s\n' "Watching src/ and public/ at http://localhost:$PORT"
