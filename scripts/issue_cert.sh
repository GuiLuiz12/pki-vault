#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_tool docker
require_tool jq
require_tool openssl
ensure_dirs

json_file="${OUT_DIR}/cert.json"

vault_cmd write -format=json "pki/issue/${ROLE}" common_name="${COMMON_NAME}" > "${json_file}"
write_cert_bundle "${json_file}"

openssl x509 -in "$(cert_path cert.pem)" -noout -subject -issuer -enddate
echo "Arquivos gerados em ${CERT_DIR}: cert.pem, key.pem, ca.pem"
