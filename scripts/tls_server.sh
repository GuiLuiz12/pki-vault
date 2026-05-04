#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_tool openssl

PORT="${PORT:-8443}"
CERT="$(cert_path cert.pem)"
KEY="$(cert_path key.pem)"

if [ ! -f "${CERT}" ] || [ ! -f "${KEY}" ]; then
  echo "Certificado ou chave nao encontrados. Execute ./scripts/issue_cert.sh primeiro." >&2
  exit 1
fi

echo "Servidor TLS em https://localhost:${PORT}"
openssl s_server -accept "${PORT}" -cert "${CERT}" -key "${KEY}" -www
