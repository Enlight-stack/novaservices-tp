#!/usr/bin/env bash
set -euo pipefail

image=${1:?Indiquer la référence GHCR par digest}
version=${2:?Indiquer le SHA du commit attendu}
port=${3:-8080}
simulate=${4:-false}

if [[ ! "$image" =~ ^ghcr\.io/[a-z0-9._-]+/[a-z0-9._-]+@sha256:[0-9a-f]{64}$ ||
      ! "$version" =~ ^[0-9a-f]{40}$ ||
      ! "$port" =~ ^[1-9][0-9]{0,4}$ || "$port" -gt 65535 ||
      ! "$simulate" =~ ^(true|false)$ ]]; then
  echo "Référence, version, port ou mode de simulation invalide." >&2
  exit 2
fi

name="novaservices-$port"
state_dir="$HOME/.local/state/novaservices"
mkdir -p "$state_dir"
exec 9>"$state_dir/$port.lock"
flock -w 30 9
docker info >/dev/null

verify() {
  local expected=$1 health found
  for attempt in $(seq 1 15); do
    if health=$(curl -fs --max-time 2 "http://127.0.0.1:$port/health") &&
       found=$(curl -fs --max-time 2 "http://127.0.0.1:$port/version" |
         python3 -c 'import json, sys; print(json.load(sys.stdin)["version"])') &&
       [[ "$found" == "$expected" ]]; then
      printf '/health %s\n/version %s\n' "$health" "$found"
      return 0
    fi
    sleep 1
  done
  printf 'Contrôle HTTP en échec. Version attendue %s, version lue %s.\n' "$expected" "${found:-indisponible}" >&2
  return 1
}

previous_id=
previous_image=
previous_version=
if previous_id=$(docker container inspect -f '{{.Id}}' "$name" 2>/dev/null); then
  previous_image=$(docker inspect -f '{{.Config.Image}}' "$previous_id")
  previous_version=$(docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$previous_id")
  [[ "$previous_image" =~ @sha256:[0-9a-f]{64}$ && "$previous_version" =~ ^[0-9a-f]{40}$ ]]
  verify "$previous_version"
  printf 'Image active avant mise à jour %s\n' "$previous_image"
fi

if [[ "$simulate" == true && -z "$previous_id" ]]; then
  echo "La simulation requiert une version fonctionnelle déjà déployée." >&2
  exit 2
fi

docker pull "$image"
revision=$(docker image inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$image")
[[ "$revision" == "$version" ]] || { echo "Le digest sélectionné ne correspond pas au commit attendu." >&2; exit 1; }

candidate_id=
old_name="$name-precedent-$$"
restore() {
  local status=$?
  trap - EXIT INT TERM
  (( status != 0 )) || return 0
  set +e
  if [[ -n "$candidate_id" ]]; then
    docker logs --tail 100 "$candidate_id"
    docker rm -f "$candidate_id" >/dev/null
  fi
  if [[ -n "$previous_id" ]]; then
    if [[ $(docker inspect -f '{{.Name}}' "$previous_id") == "/$old_name" ]]; then
      docker rename "$previous_id" "$name" || { echo "Impossible de rétablir le nom du conteneur." >&2; exit "$status"; }
    fi
    if docker start "$previous_id" >/dev/null && verify "$previous_version"; then
      printf 'Retour arrière confirmé. Image active %s\n' "$previous_image"
    else
      echo "Échec de la vérification après retour arrière." >&2
    fi
  fi
  exit "$status"
}
trap restore EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

candidate_env=()
if [[ "$simulate" == true ]]; then
  echo "Simulation activée. La version renvoyée sera volontairement incorrecte."
  candidate_env=(-e APP_VERSION=simulation-echec)
fi

candidate_id=$(docker create --restart unless-stopped -p "$port:8000" "${candidate_env[@]}" "$image")
if [[ -n "$previous_id" ]]; then
  docker stop "$previous_id" >/dev/null
  docker rename "$previous_id" "$old_name"
fi

docker rename "$candidate_id" "$name"
docker start "$candidate_id" >/dev/null
verify "$version"

if [[ -n "$previous_id" ]]; then
  previous_file="$state_dir/$port.previous"
  printf '%s %s\n' "$previous_image" "$previous_version" > "$previous_file.tmp"
  mv -f "$previous_file.tmp" "$previous_file"
fi
trap - EXIT INT TERM
if [[ -n "$previous_id" ]]; then
  docker rm "$previous_id" >/dev/null || echo "Ancien conteneur arrêté, nettoyage à vérifier." >&2
fi
printf 'Déploiement vérifié. Image active %s\n' "$image"
