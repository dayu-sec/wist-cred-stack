#!/usr/bin/env bash
# issuer root 自动轮换脚本（`scripts/rotate-issuer-root.sh`）：只做薄壳校验。
#
#   ./dev/tests/rotate-issuer-root.test.sh
#
# 固定三件事：① 调自动轮换接口并带口令；② 超时/错误非零退出并带出错误码；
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

    def do_GET(self):
        with open(os.environ["MOCK_LOG"], "a", encoding="utf-8") as log:
            log.write(
                f"{self.command} {self.path} auth={self.headers.get('authorization','')}\n"
            )
        if self.headers.get("authorization") != "Bearer test-only":
            return self._send(401, {"error": {"code": "unauthorized", "message": "bad password"}})
        if self.path != "/api/v1/issuer-keys":
            return self._send(404, {"error": {"code": "not_found", "message": "no route"}})
        if os.environ.get("MOCK_MODE") == "timeout":
            return self._send(
                200,
                {
                    "generation": 2,
                    "root_kids": ["root-1", "root-2"],
                    "root_rotation_phase": "preparing",
                    "root_rotation_pending": "root-2",
                    "root_rotation_running": False,
                    "root_rotation_last_error": "issuer root rotation root-2 timed out in phase finalize",
                },
            )
        if os.environ.get("MOCK_MODE") == "running":
            return self._send(
                200,
                {
                    "generation": 2,
                    "root_kids": ["root-1", "root-2"],
                    "root_rotation_phase": "preparing",
                    "root_rotation_pending": "root-2",
                    "root_rotation_running": True,
                    "root_rotation_last_error": None,
                },
            )
        return self._send(
            200,
            {
                "generation": 3,
                "root_kids": ["root-2"],
                "root_rotation_phase": "idle",
                "root_rotation_pending": None,
                "root_rotation_running": False,
                "root_rotation_last_error": None,
                "root_rotations": [{"status": "completed", "kid": "root-2", "generation": 3}],
            },
        )

    def do_POST(self):
        length = int(self.headers.get("content-length", "0"))
        body = self.rfile.read(length).decode()
        with open(os.environ["MOCK_LOG"], "a", encoding="utf-8") as log:
            log.write(
                f"{self.command} {self.path} auth={self.headers.get('authorization','')} body={body}\n"
            )
        if self.headers.get("authorization") != "Bearer test-only":
            return self._send(401, {"error": {"code": "unauthorized", "message": "bad password"}})
        if self.path == "/api/v1/issuer-keys/roots":
            req = json.loads(body or "{}")
            if os.environ.get("MOCK_MODE") == "timeout":
                return self._send(
                    409,
                    {"error": {"code": "root_exists", "message": "issuer root already exists"}},
                )
            kid = req.get("kid", "root-auto")
            return self._send(
                201,
                {
                    "added": True,
                    "kid": kid,
                    "generation": 2,
                    "roots": ["ecdsa-p384-sha384:" + "ab" * 97, "ecdsa-p384-sha384:" + "cd" * 97],
                    "public_key_line": "ecdsa-p384-sha384:" + "cd" * 97,
                    "root_kids": ["root-1", kid],
                    "root_rotation_pending": kid,
                    "root_rotation_phase": "preparing",
                },
            )
        if self.path != "/api/v1/issuer-keys/rotate-root":
            return self._send(404, {"error": {"code": "not_found", "message": "no route"}})
        # 轮换是异步任务：POST 立即 202，结果从 GET /api/v1/issuer-keys 轮询。
        return self._send(
            202,
            {
                "started": True,
                "status": "running",
                "root_rotation_running": True,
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
  ( cd "${STACK}" && ./scripts/rotate-issuer-root.sh "$@" )
}

echo "① --finalize：一次调用完成双签/等待/收缩"
start_server ok
out="$(run_rotate --finalize --base-url "http://127.0.0.1:${LAST_PORT}" --kid root-2 --timeout 5 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "应当成功，实际 ${rc}：${out}"
grep -q 'kid=root-2' <<<"${out}" && ok "输出新 kid" || no "输出缺少 kid"
grep -q 'generation=3' <<<"${out}" && ok "输出新 generation" || no "输出缺少 generation"
grep -q 'POST /api/v1/issuer-keys/rotate-root .*auth=Bearer test-only' "${LAST_LOG}" \
  && ok "调用自动轮换接口且带口令" || no "请求未走 rotate-root"
grep -q 'GET /api/v1/issuer-keys auth=Bearer test-only' "${LAST_LOG}" \
  && ok "轮询 GET issuer-keys 带口令" || no "未轮询 issuer-keys"
grep -q '"kid":"root-2"' "${LAST_LOG}" && ok "请求带 kid" || no "请求缺 kid"
grep -q 'test-only' <<<"${out}" && no "输出泄漏口令" || ok "输出不含口令"

echo "② 服务端超时（异步任务报错）→ 非零退出并带出错误与重试提示"
start_server timeout
out="$(run_rotate --finalize --base-url "http://127.0.0.1:${LAST_PORT}" --timeout 1 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q '未完成' <<<"${out}" && ok "提示轮换未完成" || no "缺少未完成提示：${out}"
grep -q 'timed out in phase finalize' <<<"${out}" && ok "带出服务端错误" || no "缺少服务端错误：${out}"
grep -q 'pending' <<<"${out}" && ok "提示可重试继续" || no "缺少重试提示：${out}"

echo "③ kid 非法 → 本地直接拒绝，不发请求"
start_server ok
before="$(wc -l < "${LAST_LOG}" | tr -d ' ')"
out="$(run_rotate --base-url "http://127.0.0.1:${LAST_PORT}" --kid 'Bad Kid' 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q 'kid 不合法' <<<"${out}" && ok "提示 kid 不合法" || no "缺少提示"
after="$(wc -l < "${LAST_LOG}" | tr -d ' ')"
[[ "${before}" == "${after}" ]] && ok "未发出请求" || no "非法 kid 仍发出请求"

echo "④ --add-only：只调加 root 接口，不需要 timeout、不调用 rotate-root"
start_server ok
out="$(run_rotate --add-only --base-url "http://127.0.0.1:${LAST_PORT}" --kid root-2 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "应当成功，实际 ${rc}：${out}"
grep -q 'kid=root-2' <<<"${out}" && ok "输出新 kid" || no "输出缺少 kid"
grep -q 'generation=2' <<<"${out}" && ok "输出 generation" || no "输出缺少 generation"
grep -q 'phase=preparing' <<<"${out}" && ok "输出 phase" || no "输出缺少 phase"
grep -q 'POST /api/v1/issuer-keys/roots .*auth=Bearer test-only' "${LAST_LOG}" \
  && ok "调用加 root 接口且带口令" || no "请求未走 /issuer-keys/roots"
grep -q '"kid":"root-2"' "${LAST_LOG}" && ok "请求带 kid" || no "请求缺 kid"
grep -q 'timeout_seconds' "${LAST_LOG}" && no "add-only 不应带 timeout_seconds" || ok "请求不含 timeout_seconds"
grep -q '/rotate-root' "${LAST_LOG}" && no "add-only 不应调用 rotate-root" || ok "未调用 rotate-root"

start_server timeout
out="$(run_rotate --add-only --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "add-only 失败退出码 ${rc}" || no "应失败"
grep -q 'root_exists' <<<"${out}" && ok "带出错误码" || no "缺少错误码：${out}"

echo "⑤ 默认（不传 mode flag）：只加 root，不调 rotate-root"
start_server ok
out="$(run_rotate --base-url "http://127.0.0.1:${LAST_PORT}" --kid root-9 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "应当成功，实际 ${rc}：${out}"
grep -q 'kid=root-9' <<<"${out}" && ok "输出新 kid" || no "输出缺少 kid"
grep -q 'POST /api/v1/issuer-keys/roots .*auth=Bearer test-only' "${LAST_LOG}" \
  && ok "默认调用加 root 接口" || no "默认未走 /issuer-keys/roots"
grep -q '/rotate-root' "${LAST_LOG}" && no "默认不应调用 rotate-root" || ok "未调用 rotate-root"

echo "⑥ 后台任务一直 running → 超过等待上限时退出 1 并提示仍在进行中"
start_server running
out="$(CRED_ROTATE_WAIT_LIMIT=1 run_rotate --finalize --base-url "http://127.0.0.1:${LAST_PORT}" --timeout 1 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q '仍在后台进行中' <<<"${out}" && ok "提示仍在后台进行" || no "缺少提示：${out}"
grep -q 'GET /api/v1/issuer-keys' "${LAST_LOG}" && ok "确实轮询了 issuer-keys" || no "未轮询 issuer-keys"

echo
printf '通过 %d，失败 %d\n' "${pass}" "${fail}"
[[ ${fail} -eq 0 ]]
