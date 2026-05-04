#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_tool openssl

HOST="${HOST:-localhost}"
PORT="${PORT:-8443}"
CA="$(cert_path ca.pem)"

if [ ! -f "${CA}" ]; then
  echo "CA nao encontrada: ${CA}. Execute ./scripts/issue_cert.sh primeiro." >&2
  exit 1
fi

openssl s_client \
  -connect "${HOST}:${PORT}" \
  -servername "${COMMON_NAME}" \
  -CAfile "${CA}" \
  -verify_return_error \
  </dev/null
