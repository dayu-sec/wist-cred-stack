#!/usr/bin/env bash
# 在线轮换 trust-bundle 签名钥（薄壳：生成/等待 peer/激活/切签名钥全部固化在 cred 的 Rust 接口）。
#
# 用法：
#   scripts/rotate-trust-bundle-key.sh [--kid KID] [--base-url URL] [--timeout SECONDS] [--insecure]
#
# 调用：POST /api/v1/issuer-keys/rotate-trust-bundle
#   cred 内部依次完成：生成 P-384 next 钥 → 等各 peer 确认 keyset 与算法支持 →
#   热切换 bundle 签名钥并 bump trust revision → 激活 keyset（旧钥 retired）。
#
# 地址：--base-url / CRED_BASE_URL → WEB_DOMAIN + WEB_HOST_PORT（环境或 .env）→ nginx.value.json
# 口令：CRED_ADMIN_PASSWORD → `gops sec get --show cred_web_password`
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

BASE_URL="${CRED_BASE_URL:-}"
KID=""
TIMEOUT=180
INSECURE="${CRED_INSECURE:-0}"

die() { echo "错误：$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --base-url) (($# >= 2)) || die "--base-url 需要参数"; BASE_URL="$2"; shift 2 ;;
    --kid) (($# >= 2)) || die "--kid 需要参数"; KID="$2"; shift 2 ;;
    --timeout) (($# >= 2)) || die "--timeout 需要参数"; TIMEOUT="$2"; shift 2 ;;
    --insecure) INSECURE=1; shift ;;
    -h|--help) sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "未知参数：$1（--help 查看用法）" ;;
  esac
done
[[ "${TIMEOUT}" =~ ^[0-9]+$ ]] || die "--timeout 必须是非负整数（秒）"
command -v curl >/dev/null 2>&1 || die "需要 curl"

env_value() {
  [[ -f "${STACK_ROOT}/.env" ]] && sed -n "s/^${1}=//p" "${STACK_ROOT}/.env" | tail -n 1
}
if [[ -z "${BASE_URL}" ]]; then
  domain="${WEB_DOMAIN:-$(env_value WEB_DOMAIN)}"
  port="${WEB_HOST_PORT:-$(env_value WEB_HOST_PORT)}"
  if [[ -z "${domain}" && -f "${STACK_ROOT}/configs/web/nginx.value.json" ]]; then
    domain="$(sed -n 's/.*"web_domain"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
      "${STACK_ROOT}/configs/web/nginx.value.json" | head -n 1)"
  fi
  [[ -n "${domain}" ]] || die "无法确定 cred 入口地址：请传 --base-url，或设置 CRED_BASE_URL / WEB_DOMAIN"
  port="${port:-443}"
  if [[ "${port}" == "443" || -z "${port}" ]]; then
    BASE_URL="https://${domain}"
  else
    BASE_URL="https://${domain}:${port}"
  fi
fi
BASE_URL="${BASE_URL%/}"

if [[ -n "${CRED_ADMIN_PASSWORD:-}" ]]; then
  ADMIN_PASSWORD="${CRED_ADMIN_PASSWORD}"
else
  command -v gops >/dev/null 2>&1 || die "读取页面口令需要 gops（或设置 CRED_ADMIN_PASSWORD）"
  ADMIN_PASSWORD="$(cd "${STACK_ROOT}" && gops sec get --show cred_web_password 2>/dev/null)" || ADMIN_PASSWORD=""
  [[ -n "${ADMIN_PASSWORD}" ]] || die "读不到页面口令：检查 .wist/sec-value.yml 的 cred_web_password"
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT
BODY_FILE="${TMP_DIR}/body"

CA_CERT=""
if [[ "${INSECURE}" != "1" ]]; then
  if [[ -n "${CRED_CA_CERT:-}" ]]; then
    [[ -f "${CRED_CA_CERT}" ]] || die "CA 证书不存在：${CRED_CA_CERT}（或用 --insecure）"
    CA_CERT="${CRED_CA_CERT}"
  elif [[ -f "${STACK_ROOT}/identity/cred/server.crt" ]]; then
    CA_CERT="${STACK_ROOT}/identity/cred/server.crt"
  fi
fi

json_string() {
  sed -n "s/.*\"${1}\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "${BODY_FILE}" | head -n 1
}
json_number() {
  sed -n "s/.*\"${1}\"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p" "${BODY_FILE}" | tail -n 1
}

payload="{\"timeout_seconds\":${TIMEOUT}"
if [[ -n "${KID}" ]]; then
  [[ "${KID}" =~ ^[a-z0-9][a-z0-9._-]{0,63}$ ]] || die "kid 不合法：${KID}"
  payload="${payload},\"kid\":\"${KID}\""
fi
payload="${payload}}"

args=(-sS -o "${BODY_FILE}" -w '%{http_code}' -X POST
  "${BASE_URL}/api/v1/issuer-keys/rotate-trust-bundle"
  -H "Authorization: Bearer ${ADMIN_PASSWORD}"
  -H 'content-type: application/json' -d "${payload}")
if [[ "${INSECURE}" == "1" ]]; then args+=(-k); elif [[ -n "${CA_CERT}" ]]; then args+=(--cacert "${CA_CERT}"); fi

if ! code="$(curl "${args[@]}" 2>/dev/null)"; then
  die "连接 cred 失败：${BASE_URL}/api/v1/issuer-keys/rotate-trust-bundle"
fi
if [[ "${code}" != "200" ]]; then
  err_code="$(json_string code)"
  err_msg="$(json_string message)"
  echo "错误：轮换失败（HTTP ${code}）${err_code:+ $err_code}${err_msg:+：$err_msg}" >&2
  exit 1
fi
echo "trust-bundle 签名钥轮换完成：kid=$(json_string kid) generation=$(json_number generation)"
