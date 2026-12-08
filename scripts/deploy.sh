#!/usr/bin/env bash
# usage: deploy.sh <staging|production> <image-tag>
set -euo pipefail
ENV=$1; TAG=$2
cd "$(dirname "$0")/.."
F="env/$ENV.env"
PREV=$(grep '^TAG=' "$F" | cut -d= -f2)
PORT=$(grep '^HTTP_PORT=' "$F" | cut -d= -f2)
DC="docker compose -p nepolive-$ENV --env-file $F"

echo ">> $ENV: $PREV -> $TAG"
sed -i "s/^TAG=.*/TAG=$TAG/" "$F"
$DC pull api               # all app services share this image
$DC up -d --remove-orphans # migrate runs, then the app restarts

for i in $(seq 30); do     # wait up to 60 s for /health/
  if curl -fs "http://localhost:$PORT/health/" >/dev/null; then
    echo "$PREV" > ".prev-$ENV"
    echo ">> $ENV healthy on $TAG"; exit 0
  fi
  sleep 2
done
echo "!! $ENV unhealthy: rolling back to $PREV"
sed -i "s/^TAG=.*/TAG=$PREV/" "$F"
$DC up -d
exit 1
