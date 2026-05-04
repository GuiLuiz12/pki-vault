#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_tool openssl

CERT="${CERT:-$(cert_path cert.pem)}"
ALERT_DAYS="${ALERT_DAYS:-2}"

if [ ! -f "${CERT}" ]; then
  echo "Certificado nao encontrado: ${CERT}" >&2
  exit 1
fi

expiry_epoch="$(cert_end_epoch "${CERT}")"
now_epoch="$(date +%s)"
diff_seconds="$((expiry_epoch - now_epoch))"

if [ "${diff_seconds}" -le 0 ]; then
  echo "Certificado expirado."
  exit 2
fi

diff_days="$((diff_seconds / 86400))"
diff_hours="$((diff_seconds / 3600))"

echo "Expira em ${diff_days} dias (${diff_hours} horas)"
openssl x509 -in "${CERT}" -noout -subject -issuer -enddate

if [ "${diff_days}" -lt "${ALERT_DAYS}" ]; then
  echo "[ALERTA] Certificado prestes a expirar!"
fi
