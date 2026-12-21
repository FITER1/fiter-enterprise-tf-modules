#!/usr/bin/env bash
# Builds layers/pymysql.zip: PyMySQL + cryptography (caching_sha2_password RSA auth) for the AWS Lambda python3.12 x86_64 runtime.
# Layer entries live under python/ so Lambda puts them on sys.path.
# Requires: python3 with pip, zip. Run from anywhere; output lands next to this script.
set -euo pipefail

PYMYSQL_VERSION="1.2.4"
CRYPTOGRAPHY_VERSION="51.0.1"
CFFI_VERSION="2.1.1"
PYCPARSER_VERSION="3.12"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/pymysql.zip"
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
  "PyMySQL==${PYMYSQL_VERSION}" \
  "cryptography==${CRYPTOGRAPHY_VERSION}" \
  "cffi==${CFFI_VERSION}" \
  "pycparser==${PYCPARSER_VERSION}"

find "$TMP/python" -name '__pycache__' -type d -prune -exec rm -rf {} +
find "$TMP/python" -name 'RECORD' -path '*.dist-info/*' -delete
# Normalise mtimes so rebuilds are byte-stable for the same inputs.
find "$TMP/python" -exec touch -t 202001010000 {} +

rm -f "$OUT"
( cd "$TMP" && find python -type f | LC_ALL=C sort | zip -X -q "$OUT" -@ )
echo "built $OUT ($(wc -c < "$OUT") bytes)"
