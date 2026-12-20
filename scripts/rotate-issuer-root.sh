#!/usr/bin/env bash
# 增加/轮换 issuer root（薄壳：生成新 root / keyset 双签 / 等 peer 确认 / 收缩到新 root
# 全部固化在 cred 的 Rust 接口；验证方通过 keyset 的 roots 元数据自动采纳新 root）。
#
# 用法：
#   scripts/rotate-issuer-root.sh [--kid KID] [--base-url URL] [--insecure]
#   scripts/rotate-issuer-root.sh --finalize [--kid KID] [--base-url URL] [--timeout SECONDS] [--insecure]
#
# 默认（不加参数）= 只增加 root 公钥（--add-only 等价，POST /api/v1/issuer-keys/roots）：
#   生成新 root + 旧/新双签 keyset，不检查 peer、不等确认；旧 root 仍在，现有验证方不受影响。
#   --add-only 仍可显式写（与默认等价，兼容旧用法）。
#   --finalize = 一键轮换（POST /api/v1/issuer-keys/rotate-root）：先确保新 root 已加，
#   再等依赖 keyset 的认证系统确认新 generation 后收缩到只信新 root；不可达/未确认时
#   保留双 root 的 pending，重试同一命令会从断点继续（不会重复生成 root）。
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
ADD_ONLY=1

die() { echo "错误：$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --base-url) (($# >= 2)) || die "--base-url 需要参数"; BASE_URL="$2"; shift 2 ;;
    --kid) (($# >= 2)) || die "--kid 需要参数"; KID="$2"; shift 2 ;;
    --timeout) (($# >= 2)) || die "--timeout 需要参数"; TIMEOUT="$2"; shift 2 ;;
    --add-only) ADD_ONLY=1; shift ;;
    --finalize) ADD_ONLY=0; shift ;;
    --insecure) INSECURE=1; shift ;;
    -h|--help) sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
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

if [[ "${ADD_ONLY}" == "1" ]]; then
  payload="{}"
  if [[ -n "${KID}" ]]; then
    [[ "${KID}" =~ ^[a-z0-9][a-z0-9._-]{0,63}$ ]] || die "kid 不合法：${KID}"
    payload="{\"kid\":\"${KID}\"}"
  fi
  endpoint="${BASE_URL}/api/v1/issuer-keys/roots"
else
  payload="{\"timeout_seconds\":${TIMEOUT}}"
  if [[ -n "${KID}" ]]; then
    [[ "${KID}" =~ ^[a-z0-9][a-z0-9._-]{0,63}$ ]] || die "kid 不合法：${KID}"
    payload="${payload%\}},\"kid\":\"${KID}\"}"
  fi
  endpoint="${BASE_URL}/api/v1/issuer-keys/rotate-root"
fi

args=(-sS -o "${BODY_FILE}" -w '%{http_code}' -X POST
  "${endpoint}"
  -H "Authorization: Bearer ${ADMIN_PASSWORD}"
  -H 'content-type: application/json' -d "${payload}")
if [[ "${INSECURE}" == "1" ]]; then args+=(-k); elif [[ -n "${CA_CERT}" ]]; then args+=(--cacert "${CA_CERT}"); fi

if ! code="$(curl "${args[@]}" 2>/dev/null)"; then
  die "连接 cred 失败：${endpoint}"
fi
if [[ "${ADD_ONLY}" == "1" ]]; then
  if [[ "${code}" != "200" && "${code}" != "201" ]]; then
    err_code="$(json_string code)"
    err_msg="$(json_string message)"
    echo "错误：增加 issuer root 失败（HTTP ${code}）${err_code:+ $err_code}${err_msg:+：$err_msg}" >&2
    exit 1
  fi
  echo "issuer root 已增加：kid=$(json_string kid) generation=$(json_number generation) phase=$(json_string root_rotation_phase)"
  echo "public_key_line=$(json_string public_key_line)"
  exit 0
fi
if [[ "${code}" == "200" ]]; then
  # 旧版 cred（同步执行）：直接拿到结果。
  echo "issuer root 轮换完成：kid=$(json_string kid) generation=$(json_number generation)"
  exit 0
fi
if [[ "${code}" != "202" ]]; then
  err_code="$(json_string code)"
  err_msg="$(json_string message)"
  echo "错误：root 轮换失败（HTTP ${code}）${err_code:+ $err_code}${err_msg:+：$err_msg}" >&2
  echo "提示：新 root 可能已加上（双 root 状态是安全的）；超时/未确认会保留 pending，重试同一命令会从断点继续。" >&2
  exit 1
fi

# 202 = 后台任务已启动：轮询 GET /api/v1/issuer-keys 直到 root_rotation_running 归零。
field() {
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys
d=json.load(open(sys.argv[1]))
k=sys.argv[2]
if k=="@root_kids":
    v=(d.get("root_kids") or [""])[0]
else:
    v=d.get(k)
print("" if v is None else v)' "${BODY_FILE}" "$1" 2>/dev/null && return 0
  fi
  if [[ "$1" == "@root_kids" ]]; then
    sed -n 's/.*"root_kids"[[:space:]]*:[[:space:]]*\[[[:space:]]*"\([^"]*\)".*/\1/p' "${BODY_FILE}" | head -n 1
    return 0
  fi
  sed -n "s/.*\"${1}\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "${BODY_FILE}" | head -n 1
}

poll_args=(-sS -o "${BODY_FILE}" -w '%{http_code}' "${BASE_URL}/api/v1/issuer-keys"
  -H "Authorization: Bearer ${ADMIN_PASSWORD}")
if [[ "${INSECURE}" == "1" ]]; then poll_args+=(-k); elif [[ -n "${CA_CERT}" ]]; then poll_args+=(--cacert "${CA_CERT}"); fi
wait_limit="${CRED_ROTATE_WAIT_LIMIT:-$((TIMEOUT * 2 + 60))}"
waited=0
while :; do
  if ! poll_code="$(curl "${poll_args[@]}" 2>/dev/null)"; then
    die "连接 cred 失败：${BASE_URL}/api/v1/issuer-keys"
  fi
  if [[ "${poll_code}" != "200" ]]; then
    die "查询轮换状态失败（HTTP ${poll_code}）：${BASE_URL}/api/v1/issuer-keys"
  fi
  running="false"
  if grep -q '"root_rotation_running"[[:space:]]*:[[:space:]]*true' "${BODY_FILE}"; then
    running="true"
  fi
  if [[ "${running}" != "true" ]]; then break; fi
  if (( waited >= wait_limit )); then
    echo "错误：root 轮换仍在后台进行中（已等 ${waited}s）；稍后刷新页面或查 GET /api/v1/issuer-keys。" >&2
    exit 1
  fi
  sleep 2
  waited=$((waited + 2))
done
err="$(field root_rotation_last_error)"
if [[ -n "${err}" ]]; then
  echo "错误：root 轮换未完成：${err}" >&2
  echo "提示：新 root 可能已加上（双 root 状态是安全的）；超时/未确认会保留 pending，修复后重试同一命令会从断点继续。" >&2
  exit 1
fi
echo "issuer root 轮换完成：kid=$(field '@root_kids') generation=$(field generation) phase=$(field root_rotation_phase)"
