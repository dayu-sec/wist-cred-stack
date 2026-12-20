#!/usr/bin/env bash
# trust-bundle 签名钥轮换脚本（`scripts/rotate-trust-bundle-key.sh`）：只做薄壳校验。
#
#   ./dev/tests/rotate-trust-bundle-key.test.sh
#
# 固定三件事：① 调新增的一键轮换接口并带口令；② 对端失败时非零退出并带出错误码；
# ③ kid 在前端先校验、不把明显错误的参数发出去。
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK_REAL="$(cd "${HERE}/../.." && pwd)"

TMP="$(mktemp -d)"
SERVER_PIDS=()
cleanup() {
  for pid in "${SERVER_PIDS[@]:-}"; do
    kill "${pid}" 2>/dev/null || true
    wait "${pid}" 2>/dev/null || true
  done
  rm -rf "${TMP}"
}
trap cleanup EXIT

STACK="${TMP}/stack"
SEC_FILE="${STACK}/.wist/sec-value.yml"
mkdir -p "${STACK}" "${TMP}/bin" "${STACK}/.wist"
cp -R "${STACK_REAL}/scripts" "${STACK}/scripts"

cat >"${TMP}/bin/gops" <<'FAKE'
#!/usr/bin/env bash
set -uo pipefail
sec_file="${FAKE_SEC_FILE:?}"
case "${1:-} ${2:-}" in
  "sec list")
    [[ -f "${sec_file}" ]] || exit 1
    echo '{"file":"'"${sec_file}"'","items":[]}'
    ;;
  "sec get")
    shift 2
    [[ "${1:-}" == "--show" ]] && shift
    [[ -f "${sec_file}" ]] || exit 1
    value="$(sed -n "s/^${1}:[[:space:]]*//p" "${sec_file}" | tail -n 1)"
    value="${value%\"}"; value="${value#\"}"
    [[ -n "${value}" ]] || exit 1
    printf '%s\n' "${value}"
    ;;
  *) exit 1 ;;
esac
FAKE
chmod +x "${TMP}/bin/gops"
export PATH="${TMP}/bin:${PATH}"
export FAKE_SEC_FILE="${SEC_FILE}"
printf 'cred_web_password: "test-only"\n' >"${SEC_FILE}"
chmod 600 "${SEC_FILE}"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf '  ok   %s\n' "$*"; }
no() { fail=$((fail + 1)); printf '  FAIL %s\n' "$*" >&2; }

if ! command -v python3 >/dev/null 2>&1; then
  echo "跳过：没有 python3（无法起本地 mock cred）"
  exit 0
fi

cat >"${TMP}/mock_cred.py" <<'PY'
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def _send(self, status, payload):
        data = json.dumps(payload, separators=(",", ":")).encode()
        self.send_response(status)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        length = int(self.headers.get("content-length", "0"))
        body = self.rfile.read(length).decode()
        with open(os.environ["MOCK_LOG"], "a", encoding="utf-8") as log:
            log.write(f"{self.command} {self.path} auth={self.headers.get('authorization','')} body={body}\n")
        if self.headers.get("authorization") != "Bearer test-only":
            return self._send(401, {"error": {"code": "unauthorized", "message": "bad password"}})
        if self.path != "/api/v1/issuer-keys/rotate-trust-bundle":
            return self._send(404, {"error": {"code": "not_found", "message": "no route"}})
        req = json.loads(body or "{}")
        if os.environ.get("MOCK_MODE") == "timeout":
            return self._send(
                409,
                {
                    "error": {
                        "code": "issuer_key_rotation_timeout",
                        "message": "peers have not acknowledged keyset generation 2: wist-center",
                    }
                },
            )
        kid = req.get("kid", "trust-bundle-2")
        return self._send(
            200,
            {
                "rotated": True,
                "key": {"kid": kid, "status": "active", "purpose": ["trust-bundle"]},
                "generation": 3,
            },
        )


port_file = Path(sys.argv[1])
server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
port_file.write_text(str(server.server_address[1]))
server.serve_forever()
PY

start_server() {
  local mode="$1"
  local port_file="${TMP}/port.$$.${RANDOM}"
  local log_file="${TMP}/log.$$.${RANDOM}"
  : >"${log_file}"
  rm -f "${port_file}"
  MOCK_MODE="${mode}" MOCK_LOG="${log_file}" python3 "${TMP}/mock_cred.py" "${port_file}" &
  SERVER_PIDS+=("$!")
  local tries=0
  while (( tries < 50 )); do
    [[ -s "${port_file}" ]] && break
    sleep 0.1
    tries=$((tries + 1))
  done
  [[ -s "${port_file}" ]] || { echo "mock server did not start" >&2; exit 1; }
  LAST_PORT="$(cat "${port_file}")"
  LAST_LOG="${log_file}"
}

run_rotate() {
  ( cd "${STACK}" && ./scripts/rotate-trust-bundle-key.sh "$@" )
}

echo "① 正常轮换：一次调用完成生成/等待/激活"
start_server ok
out="$(run_rotate --base-url "http://127.0.0.1:${LAST_PORT}" --kid trust-bundle-2 --timeout 5 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "应当成功，实际 ${rc}：${out}"
grep -q 'kid=trust-bundle-2' <<<"${out}" && ok "输出新 kid" || no "输出缺少 kid"
grep -q 'generation=3' <<<"${out}" && ok "输出新 generation" || no "输出缺少 generation"
grep -q 'POST /api/v1/issuer-keys/rotate-trust-bundle .*auth=Bearer test-only' "${LAST_LOG}" \
  && ok "调用一键轮换接口且带口令" || no "请求未走 rotate-trust-bundle"
grep -q '"kid":"trust-bundle-2"' "${LAST_LOG}" && ok "请求带 kid" || no "请求缺 kid"
grep -q 'test-only' <<<"${out}" && no "输出泄漏口令" || ok "输出不含口令"

echo "② 服务端门禁失败 → 非零退出并带出错误码"
start_server timeout
out="$(run_rotate --base-url "http://127.0.0.1:${LAST_PORT}" --timeout 5 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q 'issuer_key_rotation_timeout' <<<"${out}" && ok "带出错误码" || no "缺少错误码：${out}"
grep -q 'wist-center' <<<"${out}" && ok "带出未确认 peer" || no "缺少 peer 信息"

echo "③ kid 非法 → 本地直接拒绝，不发请求"
start_server ok
before="$(wc -l < "${LAST_LOG}" | tr -d ' ')"
out="$(run_rotate --base-url "http://127.0.0.1:${LAST_PORT}" --kid 'Bad Kid' 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q 'kid 不合法' <<<"${out}" && ok "提示 kid 不合法" || no "缺少提示"
after="$(wc -l < "${LAST_LOG}" | tr -d ' ')"
[[ "${before}" == "${after}" ]] && ok "未发出请求" || no "非法 kid 仍发出请求"

echo
printf '通过 %d，失败 %d\n' "${pass}" "${fail}"
[[ ${fail} -eq 0 ]]
