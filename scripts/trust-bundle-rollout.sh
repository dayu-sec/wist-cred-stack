#!/usr/bin/env bash
# 管理「trust bundle 内嵌 root 签名 issuer_keys」的灰度开关（薄壳：状态/开启/关闭）。
#
# 用法：
#   scripts/trust-bundle-rollout.sh status  [--base-url URL] [--timeout SECONDS] [--insecure]
#   scripts/trust-bundle-rollout.sh enable  [--force] [--base-url URL] [--timeout SECONDS] [--insecure]
#   scripts/trust-bundle-rollout.sh disable [--base-url URL] [--timeout SECONDS] [--insecure]
#
# 接口：
#   GET/PUT /api/v1/trust-bundle/settings   → 开关与 keyset 可用性/代次
#   GET     /api/v1/peers                   → 各 peer 的 bundle_issuer_keys 能力上报
#   GET     /api/v1/trust-bundle?format=summary → 校验 bundle 已带上 issuer_keys
#
# 安全门禁：enable 前要求所有带 endpoint 的 peer 都报告 bundle_issuer_keys=true
# （缺字段/false 都拒绝；确实要强推可用 --force）。
# 地址：--base-url / CRED_BASE_URL → WEB_DOMAIN + WEB_HOST_PORT（环境或 .env）→ nginx.value.json
# 口令：CRED_ADMIN_PASSWORD → `gops sec get --show cred_web_password`
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

ACTION=""
FORCE=0
BASE_URL="${CRED_BASE_URL:-}"
TIMEOUT=30
INSECURE="${CRED_INSECURE:-0}"

die() { echo "错误：$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    status|enable|disable)
      [[ -z "${ACTION}" ]] || die "只能指定一个动作（status / enable / disable）"
      ACTION="$1"; shift ;;
    --force) FORCE=1; shift ;;
    --base-url) (($# >= 2)) || die "--base-url 需要参数"; BASE_URL="$2"; shift 2 ;;
    --timeout) (($# >= 2)) || die "--timeout 需要参数"; TIMEOUT="$2"; shift 2 ;;
    --insecure) INSECURE=1; shift ;;
    -h|--help) sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "未知参数：$1（--help 查看用法）" ;;
  esac
done
[[ -n "${ACTION}" ]] || die "缺少动作：status / enable / disable（--help 查看用法）"
[[ "${TIMEOUT}" =~ ^[0-9]+$ ]] || die "--timeout 必须是非负整数（秒）"
command -v curl >/dev/null 2>&1 || die "需要 curl"
command -v python3 >/dev/null 2>&1 || die "需要 python3（解析 cred 响应 JSON）"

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

CA_CERT=""
if [[ "${INSECURE}" != "1" ]]; then
  if [[ -n "${CRED_CA_CERT:-}" ]]; then
    [[ -f "${CRED_CA_CERT}" ]] || die "CA 证书不存在：${CRED_CA_CERT}（或用 --insecure）"
    CA_CERT="${CRED_CA_CERT}"
  elif [[ -f "${STACK_ROOT}/identity/cred/server.crt" ]]; then
    CA_CERT="${STACK_ROOT}/identity/cred/server.crt"
  fi
fi

json_field() {
  # json_field FILE DOTTED_PATH
  python3 - "$1" "$2" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    value = json.load(handle)
for part in sys.argv[2].split("."):
    if isinstance(value, dict):
        value = value.get(part)
    else:
        value = None
        break
if value is None:
    print("null")
elif isinstance(value, bool):
    print("true" if value else "false")
else:
    print(value)
PY
}

json_error() {
  # json_error FILE -> "code: message"（不泄露口令/整段报文）
  python3 - "$1" <<'PY'
import json
import sys

try:
    with open(sys.argv[1], encoding="utf-8") as handle:
        data = json.load(handle)
    error = data.get("error") if isinstance(data, dict) else None
    if isinstance(error, dict):
        code = error.get("code") or ""
        message = error.get("message") or ""
        print(f"{code}: {message}".strip(": "))
    else:
        print("")
except Exception:
    print("")
PY
}

peer_capabilities() {
  # 每行输出：name<TAB>endpoint<TAB>bundle_issuer_keys(true|false|missing)
  # 空 endpoint 用 `-` 占位：bash `read` 的空白 IFS 会折叠连续 tab。
  python3 - "$1" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    data = json.load(handle)
peers = data.get("peers") if isinstance(data, dict) else []
for peer in peers or []:
    name = peer.get("name") or ""
    endpoint = peer.get("endpoint") or "-"
    capability = (peer.get("trust_bundle") or {}).get("bundle_issuer_keys")
    if capability is True:
        capability = "true"
    elif capability is False:
        capability = "false"
    else:
        capability = "missing"
    print(f"{name}\t{endpoint}\t{capability}")
PY
}

http_call() {
  # http_call METHOD PATH OUTFILE [PAYLOAD]
  local method="$1"
  local path="$2"
  local outfile="$3"
  local payload="${4:-}"
  local args=()
  args=(-sS -o "${outfile}" -w '%{http_code}' -X "${method}" "${BASE_URL}${path}"
    -H "Authorization: Bearer ${ADMIN_PASSWORD}")
  if [[ -n "${payload}" ]]; then
    args+=(-H 'content-type: application/json' -d "${payload}")
  fi
  if [[ "${INSECURE}" == "1" ]]; then
    args+=(-k)
  elif [[ -n "${CA_CERT}" ]]; then
    args+=(--cacert "${CA_CERT}")
  fi
  if ! RESPONSE_CODE="$(curl "${args[@]}" 2>/dev/null)"; then
    die "连接 cred 失败：${BASE_URL}${path}"
  fi
}

require_ok() {
  # require_ok METHOD PATH OUTFILE [PAYLOAD]
  local method="$1"
  local path="$2"
  local outfile="$3"
  local payload="${4:-}"
  http_call "${method}" "${path}" "${outfile}" "${payload}"
  if [[ "${RESPONSE_CODE}" != "200" ]]; then
    local detail=""
    detail="$(json_error "${outfile}")"
    die "${method} ${path} 失败（HTTP ${RESPONSE_CODE}）${detail:+：${detail}}"
  fi
}

show_status() {
  local settings_file="${TMP_DIR}/settings.json"
  local peers_file="${TMP_DIR}/peers.json"
  require_ok GET "/api/v1/trust-bundle/settings" "${settings_file}"
  require_ok GET "/api/v1/peers" "${peers_file}"

  echo "include_issuer_keys_in_bundle=$(json_field "${settings_file}" include_issuer_keys_in_bundle)"
  echo "issuer_keys_available=$(json_field "${settings_file}" issuer_keys_available)"
  echo "issuer_keys_generation=$(json_field "${settings_file}" issuer_keys_generation)"
  echo "revision=$(json_field "${settings_file}" revision)"
  echo "peers:"
  local name endpoint capability
  local any=0
  while IFS=$'\t' read -r name endpoint capability; do
    [[ -n "${name}" ]] || continue
    any=1
    if [[ -z "${endpoint}" || "${endpoint}" == "-" ]]; then
      printf '  - %s: bundle_issuer_keys=%s（无 endpoint，手动分发）\n' "${name}" "${capability}"
    else
      printf '  - %s (%s): bundle_issuer_keys=%s\n' "${name}" "${endpoint}" "${capability}"
    fi
  done < <(peer_capabilities "${peers_file}")
  [[ "${any}" == "1" ]] || echo "  (none)"
}

cmd_enable() {
  local settings_file="${TMP_DIR}/settings.json"
  local peers_file="${TMP_DIR}/peers.json"
  local summary_file="${TMP_DIR}/summary.json"

  require_ok GET "/api/v1/trust-bundle/settings" "${settings_file}"
  if [[ "$(json_field "${settings_file}" issuer_keys_available)" != "true" ]]; then
    die "cred 没有可用的 issuer keyset（需配置 [issue] signing_dir + issuer_root_key）；拒绝开启"
  fi

  require_ok GET "/api/v1/peers" "${peers_file}"
  local blocked=0
  local name endpoint capability
  echo "检查消费方能力（bundle_issuer_keys）："
  while IFS=$'\t' read -r name endpoint capability; do
    [[ -n "${name}" ]] || continue
    if [[ -z "${endpoint}" || "${endpoint}" == "-" ]]; then
      printf '  - %s: 无 endpoint（手动分发，不在推送校验范围）\n' "${name}"
      continue
    fi
    printf '  - %s: bundle_issuer_keys=%s\n' "${name}" "${capability}"
    if [[ "${capability}" != "true" ]]; then
      blocked=1
      echo "    ! 未报告支持：请先升级该 peer 并安装 identity/trust/issuer-root.pub" >&2
    fi
  done < <(peer_capabilities "${peers_file}")

  if [[ "${blocked}" == "1" ]]; then
    if [[ "${FORCE}" == "1" ]]; then
      echo "警告：仍有 peer 未报告支持，--force 继续开启" >&2
    else
      die "有 peer 未报告 bundle_issuer_keys=true；升级/补齐 root pin 后重试，或明确 --force"
    fi
  fi

  require_ok PUT "/api/v1/trust-bundle/settings" "${settings_file}" \
    '{"include_issuer_keys_in_bundle":true}'

  require_ok GET "/api/v1/trust-bundle?format=summary" "${summary_file}"
  local generation=""
  generation="$(json_field "${summary_file}" issuer_keys.generation)"
  if [[ "${generation}" == "null" || -z "${generation}" ]]; then
    die "开关已写入，但 GET /api/v1/trust-bundle?format=summary 未带回 issuer_keys（检查 signing 与 keyset 配置）"
  fi
  echo "已开启：include_issuer_keys_in_bundle=$(json_field "${settings_file}" include_issuer_keys_in_bundle) changed=$(json_field "${settings_file}" changed) issuer_keys.generation=${generation}"
}

cmd_disable() {
  local settings_file="${TMP_DIR}/settings.json"
  require_ok PUT "/api/v1/trust-bundle/settings" "${settings_file}" \
    '{"include_issuer_keys_in_bundle":false}'
  echo "已关闭：include_issuer_keys_in_bundle=$(json_field "${settings_file}" include_issuer_keys_in_bundle) changed=$(json_field "${settings_file}" changed)"
}

case "${ACTION}" in
  status) show_status ;;
  enable) cmd_enable ;;
  disable) cmd_disable ;;
esac
