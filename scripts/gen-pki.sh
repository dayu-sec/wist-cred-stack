#!/usr/bin/env bash
# 生成凭据服务（cred）↔ 验证方（X）双向认证所需的 PKI 与接入包（密钥/证书生成固化在 `wist-pki`）。
#
# 用法：
#   scripts/gen-pki.sh [identity_dir] [name=host[=endpoint] ...]
#
# 产物（幂等：CA 与已签证书不重签；新生成一律 ECDSA P-384）：
#   ca-s.crt/.key     站点服务器 CA（运行期按 CSR 签验证方证书）
#   ca-i.crt/.key     内部服务 CA（签 cred 客户端证书）
#   cred-client.crt/.key  cred 客户端证书（EKU=clientAuth）
#   signing.key/.pub、trust-bundle.key/.pub、issuer-root.key/.pub
#   onboarding/<name>/  给 X 的接入包（只有公开材料）
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "${SCRIPT_DIR}/lib/wist-pki.sh"

IDENTITY_DIR="${1:-identity/cred}"
if [[ $# -gt 0 ]]; then shift; fi
PEER_SPECS="$*"
if [[ -z "${PEER_SPECS}" ]]; then
  PEER_SPECS="wist-ingest=ingest.internal=https://ingest.internal:19443/api/v1/internal/credentials"
fi

note() { echo "  $*"; }
mkdir -p "${IDENTITY_DIR}" "${IDENTITY_DIR}/onboarding" "${IDENTITY_DIR}/signing"

# ── 签名钥（P-384；存在不动）───────────────────────────────────────────────
wist_pki key ensure --key "${IDENTITY_DIR}/signing.key" --alg p384 \
  --public-line "${IDENTITY_DIR}/signing.pub"
wist_pki key ensure --key "${IDENTITY_DIR}/trust-bundle.key" --alg p384 \
  --public-line "${IDENTITY_DIR}/trust-bundle-signing.pub"
wist_pki key ensure --key "${IDENTITY_DIR}/issuer-root.key" --alg p384 \
  --public-line "${IDENTITY_DIR}/issuer-root.pub"

# ── 两把 CA + cred 客户端证书 ───────────────────────────────────────────────
wist_pki ca ensure --cert "${IDENTITY_DIR}/ca-s.crt" --key "${IDENTITY_DIR}/ca-s.key" \
  --cn "wist site server CA" --days 3650
wist_pki ca ensure --cert "${IDENTITY_DIR}/ca-i.crt" --key "${IDENTITY_DIR}/ca-i.key" \
  --cn "wist internal service CA" --days 3650
wist_pki leaf ensure --cert "${IDENTITY_DIR}/cred-client.crt" --key "${IDENTITY_DIR}/cred-client.key" \
  --cn "wist-cred" --san "DNS:wist-cred" --days 730 --eku clientAuth \
  --ca-cert "${IDENTITY_DIR}/ca-i.crt" --ca-key "${IDENTITY_DIR}/ca-i.key" --refresh missing

# ── 每个验证方一个接入包（只给新名字补公开材料）────────────────────────────
for spec in ${PEER_SPECS}; do
  case "${spec}" in
    *=*) name="${spec%%=*}"; rest="${spec#*=}" ;;
    *)   echo "peer 规格必须是 name=host，收到：${spec}" >&2; exit 2 ;;
  esac
  host="${rest%%=*}"
  if [[ "${rest}" == *=* ]]; then endpoint="${rest#*=}"; else endpoint=""; fi
  if [[ -z "${name}" || -z "${host}" ]]; then
    echo "peer 规格 name/host 都不能为空：${spec}" >&2
    exit 2
  fi
  if [[ ! "${name}" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]]; then
    echo "peer 名只能用 [a-z0-9-] 且首尾为字母数字：${name}" >&2
    exit 2
  fi
  if [[ -n "${endpoint}" ]]; then
    case "${endpoint}" in
      https://*) ;;
      *) echo "  ✗ ${name} 的收数地址必须是 https://（推送走双向 TLS）：${endpoint}" >&2; exit 2 ;;
    esac
  fi

  dest="${IDENTITY_DIR}/onboarding/${name}"
  if [[ -f "${dest}/server.key" || -f "${dest}/server.crt" ]]; then
    rm -f "${dest}/server.key" "${dest}/server.crt"
    note "已删除旧版遗留的 ${name} 服务器密钥/证书（X 端请重新接入）"
  fi
  mkdir -p "${dest}"
  if ! cmp -s "${IDENTITY_DIR}/ca-i.crt" "${dest}/client-ca.pem"; then
    cp "${IDENTITY_DIR}/ca-i.crt" "${dest}/client-ca.pem"
    chmod 644 "${dest}/client-ca.pem"
  fi
  if [[ ! -f "${dest}/peer.json" ]] \
      || ! grep -q "\"endpoint\": \"${endpoint}\"" "${dest}/peer.json" 2>/dev/null; then
    cat >"${dest}/peer.json" <<EOF
{
  "name": "${name}",
  "host": "${host}",
  "endpoint": "${endpoint}"
}
EOF
    chmod 644 "${dest}/peer.json"
    note "${name}（${host}）接入包就绪"
  else
    note "${name}（${host}）接入包已存在，跳过"
  fi
done

# ── 演示用验证方（可选；证书由 CA-S 签，种子写入 onboarding）───────────────
DEMO_PEER="${CRED_DEMO_PEER:-}"
if [[ -n "${DEMO_PEER}" ]]; then
  demo_dir="$(dirname "${IDENTITY_DIR}")/demo-peer"
  mkdir -p "${demo_dir}"
  wist_pki leaf ensure --cert "${demo_dir}/server.crt" --key "${demo_dir}/server.key" \
    --cn "${DEMO_PEER}" --san "DNS:${DEMO_PEER}" --days 730 --eku serverAuth \
    --ca-cert "${IDENTITY_DIR}/ca-s.crt" --ca-key "${IDENTITY_DIR}/ca-s.key" --refresh missing
  install -m 644 "${IDENTITY_DIR}/ca-i.crt" "${demo_dir}/client-ca.pem"
  install -m 644 "${IDENTITY_DIR}/signing.pub" "${demo_dir}/issuer-signing.pub"

  demo_roles="${CRED_DEMO_PEER_ROLES:-read,investigation:run}"
  demo_roles_json="$(printf '%s' "${demo_roles}" | tr ',' '\n' \
    | awk '{ gsub(/^[ \t]+|[ \t]+$/, ""); if ($0 != "") printf "%s\"%s\"", (n++ ? ", " : ""), $0 }')"
  demo_seed="${IDENTITY_DIR}/onboarding/${DEMO_PEER}"
  mkdir -p "${demo_seed}"
  cat >"${demo_seed}/peer.json" <<EOF
{
  "name": "${DEMO_PEER}",
  "host": "${DEMO_PEER}",
  "endpoint": "https://${DEMO_PEER}:19443/api/v1/internal/credentials",
  "roles": [${demo_roles_json}]
}
EOF
  chmod 644 "${demo_seed}/peer.json"
  note "演示验证方种子：${demo_seed}/peer.json（roles: ${demo_roles}）"
fi

echo
note "CA-S / CA-I / cred 客户端证书 / 签名钥（P-384）已就绪：${IDENTITY_DIR}"
note "验证方接入包：${IDENTITY_DIR}/onboarding/<name>/"
