#!/usr/bin/env bash
# 新生成的密钥/证书统一为 ECDSA P-384（不再生成 RSA / Ed25519 / P-256）。
#
#   ./dev/tests/p384-algorithm.test.sh
#
# 覆盖 `scripts/init-cred.sh` 与 `scripts/gen-pki.sh` 的全部新生成物：
#   CA-S / CA-I / 授权签名钥 / trust-bundle 钥 / issuer-root 钥 / cred 客户端证书 / 站点证书。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK_REAL="$(cd "${HERE}/../.." && pwd)"

# 开发态/CI：优先用已构建的 wist-pki CLI；没有则让脚本走 cargo 回落。
_WIST_PKI_REAL="${STACK_REAL}/../../wist/wist-pki"
if [[ -x "${_WIST_PKI_REAL}/target/debug/wist-pki" ]]; then
  export WIST_PKI_BIN="${_WIST_PKI_REAL}/target/debug/wist-pki"
elif [[ -x "${_WIST_PKI_REAL}/target/release/wist-pki" ]]; then
  export WIST_PKI_BIN="${_WIST_PKI_REAL}/target/release/wist-pki"
elif [[ -f "${_WIST_PKI_REAL}/Cargo.toml" ]]; then
  export WIST_PKI_MANIFEST="${_WIST_PKI_REAL}/Cargo.toml"
fi

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

STACK="${TMP}/stack"
SEC_FILE="${STACK}/.wist/sec-value.yml"
mkdir -p "${STACK}" "${STACK}/.wist" "${TMP}/bin"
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
    value="${value%\"}"
    value="${value#\"}"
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

assert_key_p384() {
  local file="$1"
  if openssl pkey -in "${file}" -text -noout 2>/dev/null | head -n 1 | grep -q '384 bit'; then
    ok "私钥 P-384：${file#"${STACK}/"}"
  else
    no "私钥不是 P-384：${file}（$(openssl pkey -in "${file}" -text -noout 2>/dev/null | head -n 1)）"
  fi
}

assert_cert_p384() {
  local file="$1"
  if openssl x509 -in "${file}" -noout -text 2>/dev/null | grep -q 'secp384r1'; then
    ok "证书 P-384：${file#"${STACK}/"}"
  else
    no "证书不是 P-384：${file}"
  fi
}

echo "① init-cred：站点证书 + 签名钥 / trust-bundle / issuer-root"
if (cd "${STACK}" && ./scripts/init-cred.sh configs/cred example.test >/dev/null 2>&1); then
  ok "init-cred 退出码 0"
else
  no "init-cred 失败"
fi
for key in identity/cred/server.key identity/cred/signing.key \
  identity/cred/trust-bundle.key identity/cred/issuer-root.key; do
  if [[ -f "${STACK}/${key}" ]]; then assert_key_p384 "${STACK}/${key}"; else no "缺文件：${key}"; fi
done
assert_cert_p384 "${STACK}/identity/cred/server.crt"

signing_pub="$(cat "${STACK}/identity/cred/signing.pub" 2>/dev/null || true)"
if [[ "${signing_pub}" =~ ^ecdsa-p384-sha384:[0-9a-f]{194}$ ]]; then
  ok "signing.pub 是 P-384 行（194 hex）"
else
  no "signing.pub 格式不对：'${signing_pub}'"
fi

echo "② gen-pki：CA-S / CA-I / cred 客户端证书"
if (cd "${STACK}" && ./scripts/gen-pki.sh identity/cred \
  'wist-center=center.internal=https://center.internal:19443/api/v1/internal/credentials' >/dev/null 2>&1); then
  ok "gen-pki 退出码 0"
else
  no "gen-pki 失败"
fi
for key in identity/cred/ca-s.key identity/cred/ca-i.key identity/cred/cred-client.key; do
  if [[ -f "${STACK}/${key}" ]]; then assert_key_p384 "${STACK}/${key}"; else no "缺文件：${key}"; fi
done
for cert in identity/cred/ca-s.crt identity/cred/ca-i.crt identity/cred/cred-client.crt; do
  if [[ -f "${STACK}/${cert}" ]]; then assert_cert_p384 "${STACK}/${cert}"; else no "缺文件：${cert}"; fi
done

echo
printf '通过 %d，失败 %d\n' "${pass}" "${fail}"
[[ ${fail} -eq 0 ]]
