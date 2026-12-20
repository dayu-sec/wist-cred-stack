#!/usr/bin/env bash
# trust-bundle 内嵌 keyset 灰度脚本（`scripts/trust-bundle-rollout.sh`）：只做薄壳校验。
#
#   ./dev/tests/trust-bundle-rollout.test.sh
#
# 覆盖：status 展示、能力门禁、--force、keyset 不可用拒绝、开启后 summary 校验、关闭。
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

STATE = {"enabled": False, "revision": 1}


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

    def _record(self, body=""):
        with open(os.environ["MOCK_LOG"], "a", encoding="utf-8") as log:
            log.write(
                f"{self.command} {self.path} auth={self.headers.get('authorization','')} body={body}\n"
            )

    def _authorized(self):
        if self.headers.get("authorization") != "Bearer test-only":
            self._send(401, {"error": {"code": "unauthorized", "message": "bad password"}})
            return False
        return True

    def _peers(self):
        mode = os.environ.get("MOCK_PEERS", "ready")
        if mode == "ready":
            return [
                {
                    "name": "wist-center",
                    "endpoint": "https://center.internal:19443/x",
                    "trust_bundle": {"bundle_issuer_keys": True},
                }
            ]
        if mode == "manual":
            return [
                {
                    "name": "manual-peer",
                    "endpoint": None,
                    "trust_bundle": {"bundle_issuer_keys": False},
                }
            ]
        return [
            {
                "name": "wist-center",
                "endpoint": "https://center.internal:19443/x",
                "trust_bundle": {"bundle_issuer_keys": False},
            },
            {
                "name": "old-peer",
                "endpoint": "https://old.internal:19443/x",
                "trust_bundle": {},
            },
        ]

    def do_GET(self):
        self._record()
        if not self._authorized():
            return
        available = os.environ.get("MOCK_AVAILABLE", "1") == "1"
        if self.path == "/api/v1/trust-bundle/settings":
            return self._send(
                200,
                {
                    "include_issuer_keys_in_bundle": STATE["enabled"],
                    "issuer_keys_available": available,
                    "issuer_keys_generation": 1,
                    "revision": STATE["revision"],
                },
            )
        if self.path == "/api/v1/peers":
            return self._send(
                200, {"peers": self._peers(), "script_ttl_seconds": 900}
            )
        if self.path == "/api/v1/trust-bundle?format=summary":
            return self._send(
                200,
                {
                    "revision": STATE["revision"],
                    "include_issuer_keys_in_bundle": STATE["enabled"],
                    "issuer_keys": {"generation": 1} if STATE["enabled"] else None,
                },
            )
        return self._send(404, {"error": {"code": "not_found", "message": "no route"}})

    def do_PUT(self):
        length = int(self.headers.get("content-length", "0"))
        body = self.rfile.read(length).decode()
        self._record(body)
        if not self._authorized():
            return
        if self.path != "/api/v1/trust-bundle/settings":
            return self._send(404, {"error": {"code": "not_found", "message": "no route"}})
        if os.environ.get("MOCK_PUT_ERROR") == "1":
            return self._send(
                503,
                {"error": {"code": "trust_unavailable", "message": "no signing key"}},
            )
        requested = bool(json.loads(body or "{}").get("include_issuer_keys_in_bundle"))
        changed = requested != STATE["enabled"]
        STATE["enabled"] = requested
        if changed:
            STATE["revision"] += 1
        return self._send(
            200,
            {
                "include_issuer_keys_in_bundle": STATE["enabled"],
                "changed": changed,
                "revision": STATE["revision"],
            },
        )


port_file = Path(sys.argv[1])
server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
port_file.write_text(str(server.server_address[1]))
server.serve_forever()
PY

start_server() {
  local peers="$1"
  local available="${2:-1}"
  local put_error="${3:-0}"
  local port_file="${TMP}/port.$$.${RANDOM}"
  local log_file="${TMP}/log.$$.${RANDOM}"
  : >"${log_file}"
  rm -f "${port_file}"
  MOCK_PEERS="${peers}" MOCK_AVAILABLE="${available}" MOCK_PUT_ERROR="${put_error}" \
    MOCK_LOG="${log_file}" python3 "${TMP}/mock_cred.py" "${port_file}" &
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

run_rollout() {
  ( cd "${STACK}" && ./scripts/trust-bundle-rollout.sh "$@" )
}

echo "① status：展示开关、keyset 代次与每个 peer 的能力"
start_server ready 1
out="$(run_rollout status --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "应当成功，实际 ${rc}：${out}"
grep -q 'include_issuer_keys_in_bundle=false' <<<"${out}" && ok "输出开关" || no "缺少开关"
grep -q 'issuer_keys_generation=1' <<<"${out}" && ok "输出 keyset 代次" || no "缺少代次"
grep -q 'wist-center.*bundle_issuer_keys=true' <<<"${out}" && ok "输出 peer 能力" || no "缺少 peer 能力：${out}"
grep -q 'test-only' <<<"${out}" && no "输出泄漏口令" || ok "输出不含口令"

echo "② enable：能力不满足时拒绝且不发 PUT"
start_server not_ready 1
out="$(run_rollout enable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q '未报告 bundle_issuer_keys=true' <<<"${out}" && ok "提示门禁原因" || no "缺少门禁提示：${out}"
grep -q 'old-peer' <<<"${out}" && ok "带出未就绪 peer" || no "缺少 peer 名：${out}"
if grep -q '^PUT ' "${LAST_LOG}"; then no "门禁失败仍发出 PUT"; else ok "未发出 PUT"; fi

echo "③ enable --force：允许强推并校验 summary 带回 issuer_keys"
out="$(run_rollout enable --force --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "应当成功，实际 ${rc}：${out}"
grep -q 'PUT /api/v1/trust-bundle/settings .*body={"include_issuer_keys_in_bundle":true}' "${LAST_LOG}" \
  && ok "PUT 打开开关" || no "PUT 报文不对：$(cat "${LAST_LOG}")"
grep -q 'GET /api/v1/trust-bundle?format=summary' "${LAST_LOG}" && ok "校验 summary" || no "未校验 summary"
grep -q 'issuer_keys.generation=1' <<<"${out}" && ok "输出 keyset 代次" || no "缺少代次：${out}"

echo "④ enable：idempotent 已开启时 changed=false 仍成功"
start_server ready 1
out="$(run_rollout enable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "首次开启成功" || no "首次开启失败：${out}"
out="$(run_rollout enable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "应当成功，实际 ${rc}：${out}"
grep -q 'changed=false' <<<"${out}" && ok "报告 changed=false" || no "缺少 changed=false：${out}"

echo "⑤ enable：cred 无可用 keyset 时拒绝"
start_server ready 0
out="$(run_rollout enable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q '没有可用的 issuer keyset' <<<"${out}" && ok "提示 keyset 不可用" || no "缺少提示：${out}"
if grep -q '^PUT ' "${LAST_LOG}"; then no "无 keyset 仍发出 PUT"; else ok "未发出 PUT"; fi

echo "⑥ disable：关闭开关"
start_server ready 1
out="$(run_rollout enable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "先开启成功" || no "开启失败：${out}"
out="$(run_rollout disable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "关闭退出码 0" || no "关闭失败：${out}"
grep -q 'PUT /api/v1/trust-bundle/settings .*body={"include_issuer_keys_in_bundle":false}' "${LAST_LOG}" \
  && ok "PUT 关闭开关" || no "PUT 报文不对：$(cat "${LAST_LOG}")"
grep -q 'include_issuer_keys_in_bundle=false' <<<"${out}" && ok "输出已关闭" || no "输出不对：${out}"

echo "⑦ 服务端错误：非零退出并带出错误码"
start_server ready 1 1
out="$(run_rollout enable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -ne 0 ]] && ok "退出码 ${rc}" || no "应失败"
grep -q 'trust_unavailable' <<<"${out}" && ok "带出错误码" || no "缺少错误码：${out}"

echo "⑧ 无 endpoint 的 peer 不阻塞 enable"
start_server manual 1
out="$(run_rollout enable --base-url "http://127.0.0.1:${LAST_PORT}" 2>&1)"; rc=$?
[[ ${rc} -eq 0 ]] && ok "退出码 0" || no "手动 peer 不应阻塞：${out}"

echo
printf '通过 %d，失败 %d\n' "${pass}" "${fail}"
[[ ${fail} -eq 0 ]]
