#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_tool docker
require_tool jq

if ! vault_available; then
  echo "Vault indisponivel. Suba o ambiente com: docker compose up -d" >&2
  exit 1
fi

if ! vault_cmd secrets list -format=json | jq -e 'has("pki/")' >/dev/null; then
  vault_cmd secrets enable pki
else
  echo "PKI ja habilitada em pki/"
fi

vault_cmd secrets tune -max-lease-ttl=87600h pki

if ! vault_cmd read -format=json pki/cert/ca >/dev/null 2>&1; then
  vault_cmd write pki/root/generate/internal common_name="${DOMAIN}" ttl=87600h >/dev/null
  echo "Root CA gerada para ${DOMAIN}"
else
  echo "Root CA ja existe para pki/"
fi

vault_cmd write pki/config/urls \
  issuing_certificates="${VAULT_ADDR}/v1/pki/ca" \
  crl_distribution_points="${VAULT_ADDR}/v1/pki/crl" >/dev/null

vault_cmd write "pki/roles/${ROLE}" \
  allowed_domains="${DOMAIN}" \
  allow_subdomains=true \
  max_ttl="72h" >/dev/null

echo "PKI pronta: dominio=${DOMAIN}, role=${ROLE}, Vault=${VAULT_ADDR}"
