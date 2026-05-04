#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_tool docker
require_tool jq
require_tool openssl
ensure_dirs

CERT="$(cert_path cert.pem)"
RENEW_THRESHOLD_HOURS="${RENEW_THRESHOLD_HOURS:-48}"
threshold_seconds="$((RENEW_THRESHOLD_HOURS * 3600))"
should_renew=false

if [ ! -f "${CERT}" ]; then
  echo "Certificado atual nao existe. Emitindo novo certificado."
  should_renew=true
elif ! openssl x509 -checkend "${threshold_seconds}" -noout -in "${CERT}" >/dev/null 2>&1; then
  echo "Certificado expira em menos de ${RENEW_THRESHOLD_HOURS} horas. Renovando."
  should_renew=true
else
  echo "Certificado ainda valido por mais de ${RENEW_THRESHOLD_HOURS} horas. Renovacao ignorada."
fi

if [ "${should_renew}" != "true" ]; then
  exit 0
fi

json_file="${OUT_DIR}/renewed-cert.json"
vault_cmd write -format=json "pki/issue/${ROLE}" common_name="${COMMON_NAME}" > "${json_file}"
write_cert_bundle "${json_file}"

echo "Certificado renovado em ${CERT_DIR}"
echo "Recarregando servico..."
