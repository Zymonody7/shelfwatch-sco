#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
docker compose up -d --build
docker compose exec -T sco /home/irisowner/shelfwatch/bootstrap.sh
