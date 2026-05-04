#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

VAULT_ADDR="${VAULT_ADDR:-http://127.0.0.1:8200}"
VAULT_TOKEN="${VAULT_TOKEN:-root}"
DOMAIN="${DOMAIN:-lab.local}"
COMMON_NAME="${COMMON_NAME:-app.lab.local}"
ROLE="${ROLE:-web}"
CERT_DIR="${CERT_DIR:-${PROJECT_ROOT}/certs}"
OUT_DIR="${OUT_DIR:-${PROJECT_ROOT}/out}"

docker_compose() {
  if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    docker compose \
      --project-directory "${PROJECT_ROOT}" \
      -f "${PROJECT_ROOT}/docker-compose.yml" \
      "$@"
    return 0
  fi

  if command -v docker-compose >/dev/null 2>&1; then
    docker-compose \
      -f "${PROJECT_ROOT}/docker-compose.yml" \
      "$@"
    return 0
  fi

  echo "Docker Compose nao encontrado." >&2
  return 1
}

vault_cmd() {
  if command -v vault >/dev/null 2>&1; then
    VAULT_ADDR="${VAULT_ADDR}" VAULT_TOKEN="${VAULT_TOKEN}" vault "$@"
    return
  fi

  docker_compose exec -T \
    -e VAULT_ADDR="${VAULT_ADDR}" \
    -e VAULT_TOKEN="${VAULT_TOKEN}" \
    vault vault "$@"
}

vault_available() {
  vault_cmd status >/dev/null 2>&1
}

require_tool() {
  local tool="$1"
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "Ferramenta obrigatoria nao encontrada: ${tool}" >&2
    exit 1
  fi
}

ensure_dirs() {
  mkdir -p "${CERT_DIR}" "${OUT_DIR}"
}

cert_path() {
  printf '%s/%s\n' "${CERT_DIR}" "$1"
}

cert_end_epoch() {
  local cert_file="$1"
  local expiry
  expiry="$(openssl x509 -in "${cert_file}" -noout -enddate | cut -d= -f2-)"

  if date -d "${expiry}" +%s >/dev/null 2>&1; then
    date -d "${expiry}" +%s
    return
  fi

  if date -j -f "%b %e %T %Y %Z" "${expiry}" +%s >/dev/null 2>&1; then
    date -j -f "%b %e %T %Y %Z" "${expiry}" +%s
    return
  fi

  echo "Nao foi possivel converter a data de expiracao: ${expiry}" >&2
  return 1
}

write_cert_bundle() {
  local json_file="$1"
  ensure_dirs

  local tmp_dir
  tmp_dir="$(mktemp -d "${OUT_DIR}/cert-write.XXXXXX")"

  jq -r '.data.certificate' "${json_file}" > "${tmp_dir}/cert.pem"
  jq -r '.data.private_key' "${json_file}" > "${tmp_dir}/key.pem"
  jq -r '.data.issuing_ca' "${json_file}" > "${tmp_dir}/ca.pem"

  if grep -q '^null$' "${tmp_dir}/cert.pem" || grep -q '^null$' "${tmp_dir}/key.pem" || grep -q '^null$' "${tmp_dir}/ca.pem"; then
    echo "Resposta do Vault nao contem certificado, chave privada ou CA emissora." >&2
    rm -rf "${tmp_dir}"
    return 1
  fi

  mv "${tmp_dir}/cert.pem" "$(cert_path cert.pem)"
  mv "${tmp_dir}/key.pem" "$(cert_path key.pem)"
  mv "${tmp_dir}/ca.pem" "$(cert_path ca.pem)"
  chmod 600 "$(cert_path key.pem)"
  rm -rf "${tmp_dir}"
}
