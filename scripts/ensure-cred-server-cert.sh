#!/usr/bin/env bash
# 确保入口（wist-cred-web 的 nginx）站点身份 identity/cred/server.{crt,key}（P-384 自签）。
# 幂等：证书与私钥都在就跳过 —— 重新生成会让浏览器已接受的证书失效。
set -euo pipefail

IDENTITY_DIR="${1:-identity/cred}"
DOMAIN="${2:-}"
if [[ -z "${DOMAIN}" ]]; then
  echo "用法: $0 <identity_dir> <domain>" >&2
  exit 2
fi

. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/wist-pki.sh"

CRT="${IDENTITY_DIR}/server.crt"
KEY="${IDENTITY_DIR}/server.key"
if [[ -f "${CRT}" && -f "${KEY}" ]]; then
  echo "  站点证书已存在，跳过：${CRT}"
  exit 0
fi

wist_pki leaf ensure \
  --cert "${CRT}" --key "${KEY}" \
  --cn "${DOMAIN}" --san "DNS:${DOMAIN}" \
  --days 825 --self-signed --eku serverAuth --refresh missing
echo "  已生成/确认自签站点证书：${CRT}（CN=${DOMAIN}）"
