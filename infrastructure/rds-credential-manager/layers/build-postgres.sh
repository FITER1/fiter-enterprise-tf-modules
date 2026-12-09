#!/usr/bin/env bash
# Builds layers/postgres.zip: psycopg3 (binary) for the AWS Lambda python3.12 x86_64 runtime.
# Layer entries live under python/ so Lambda puts them on sys.path.
# Requires: python3 with pip, zip. Run from anywhere; output lands next to this script.
set -euo pipefail

PSYCOPG_VERSION="3.2.6"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/postgres.zip"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/python"
python3 -m pip install \
  --platform manylinux2014_x86_64 \
  --implementation cp \
  --python-version 3.12 \
  --only-binary=:all: \
  --no-compile \
  --target "$TMP/python" \
  "psycopg==${PSYCOPG_VERSION}" \
  "psycopg-binary==${PSYCOPG_VERSION}" \
  "psycopg-pool==${PSYCOPG_VERSION}" \
  "typing-extensions==4.16.0"

find "$TMP/python" -name '__pycache__' -type d -prune -exec rm -rf {} +
find "$TMP/python" -name 'RECORD' -path '*.dist-info/*' -delete
# Normalise mtimes so rebuilds are byte-stable for the same inputs.
find "$TMP/python" -exec touch -t 202001010000 {} +

rm -f "$OUT"
( cd "$TMP" && find python -type f | LC_ALL=C sort | zip -X -q "$OUT" -@ )
echo "built $OUT ($(wc -c < "$OUT") bytes)"
