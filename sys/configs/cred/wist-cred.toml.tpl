# wist-cred 运行配置**模板**（handlebars，由 localize 渲染）。
# src: 本文件（sys/configs/cred/wist-cred.toml.tpl）
# dst: configs/cred/wist-cred.toml（sys/docker-compose.yml 只把这个文件只读挂到容器 /wist-cred）
# 渲染值：configs/cred/wist-cred.value.json（scripts/init-cred.sh 生成）
#
# 两条与容器强相关的项（设计文档 S1 / S3）：
#   - `listen_addr` 必须是**容器在专用网段里的私网 IP**，不能是 0.0.0.0 ——
#     加载期会拒绝绑定 unspecified 地址（同一份代码绑到公网就是后门）；
#   - `trusted_peers` 只放 web 的地址：多一道锁（谁都不该从别的地址直接调 cred）。
#
# 人是怎么被验证的（`mode`）：
#   - `token`（本栈用）：页面里输口令 → 请求带 `Authorization: Bearer <口令>`，
#     **cred 自己验**（配置里只有口令的 sha256）。口令真值在栈根 `.wist/sec-value.yml`
#     的 `cred_web_password`，由 `WIST_CRED_SEC_FILE` 指向的文件在**加载时**展开、算完即丢。
#   - 曾经的 `ingress`（身份由反代注入 `x-wist-operator`）在 cred 0.7.0 已删除：
#     那等于信任一个客户端可伪造的头。开发态（`dev/svc.sh`）也走 `token`。
#
# 凭据本身**不落密钥**：明文只在创建响应里出现一次，库里只有 sha256 摘要。
# 认证系统（验证方 X）**不在这份配置里**：它们落在 `state/peers.json`，运行期可增删。

[server]
listen_addr = "{{cred_ip}}:8443"
mode = "token"
# 只写占位符：明文绝不落到这份渲染物里（它会进包、进备份、谁都能 cat）。
admin_password = "${SEC_CRED_WEB_PASSWORD}"
trusted_peers = ["{{web_ip}}/32"]
# 对外基址（带端口）：接入脚本里的“交 CSR”地址由 cred 拼**绝对地址**，
# 而 nginx 默认的 `$host` 不带端口 —— 不配就会把 `:4444` 弄丢，登记打到 443 上去。
public_base_url = "{{public_base_url}}"

[storage]
# 只存 sha256 摘要；目录由 compose 挂载，可写。
path = "/wist-cred/state/credentials.db"
# 安全资源（集合 / 订阅者 / 密文信封）；只存密文，明文不落盘。
secrets_path = "/wist-cred/state/secrets.json"

[issue]
digest = "sha256"
max_ttl_seconds = {{max_ttl_seconds}}
break_glass_max_ttl_seconds = {{break_glass_max_ttl_seconds}}
overlap_seconds = {{overlap_seconds}}
# 授权记录的签发钥（P-384；旧 Ed25519 只读兼容）：由 scripts/gen-pki.sh 生成在 identity/cred/signing.key。
# 它签的是“角色 / 有效期 / 撤销状态”这些授权内容；X 收到时和从磁盘上加载时都验。
signing_key = "/wist-cred/identity/signing.key"
# issuer keyset（root 签名的公钥集合）：目录可写（运行期生成新凭据钥），
# root 私钥只读（签 keyset）；旧 signing_key 作为 legacy-1 保留过渡。
signing_dir = "/wist-cred/identity/signing"
# 首次 bootstrap 的 root 私钥；之后 root 集合由 cred 自己维护在 signing_dir/issuer-roots.json，
# 自动轮换生成的新 root 私钥落在可写的 signing_dir/roots/ 下。
issuer_root_key = "/wist-cred/identity/issuer-root.key"
issuer_root_alg = "ecdsa-p384-sha384"
# root 自动轮换周期（天）；0 = 关闭（仍可手动调用 /api/v1/issuer-keys/rotate-root）。
issuer_root_rotate_days = {{issuer_root_rotate_days}}
# trust bundle 签名钥（P-384；与授权记录签名钥用途分离）：签信任锚 bundle，
# 由 scripts/gen-pki.sh 生成在 identity/cred/trust-bundle.key。未配时锚 API 仍可用，
# 但 bundle 生成/下发返回 503 trust_bundle_signing_unavailable。
trust_bundle_signing_key = "/wist-cred/identity/trust-bundle.key"
trust_bundle_signing_alg = "ecdsa-p384-sha384"
trust_bundle_signing_kid = "trust-bundle-1"

[trust]
# 信任锚存储（单文件 JSON，0600，tmp+rename）；revision 随变更/启用锚到期递增。
store_path = "/wist-cred/state/trust-anchors.json"
expiry_warn_days = 30
# 灰度开关：是否在 trust bundle 中内嵌 root 签名的 issuer_keys（长期升级路径）。
# 默认关闭；先升级所有验证方并确认 /healthz 的 bundle_issuer_keys=true 后再用
# scripts/trust-bundle-rollout.sh enable 打开。
include_issuer_keys_in_bundle = false
# 主动拉取认证系统信任锚（GET {peer_origin}/api/v1/internal/trust-anchors）的周期（秒）；
# 0 = 关闭后台自动拉取（手动 API / 页面仍可触发）。采集心跳的 trust_anchors_revision 变化会立即拉。
pull_interval_seconds = {{trust_pull_interval_seconds}}

# ── 推送到认证系统：**一套身份，所有认证系统共用** ────────────────────────
# 两个方向不是同一把 CA：client_* 由 CA-I 签（证明"我是 cred"），
# ca 是 CA-S 信任锚（校 X 的服务器证书）。
# 没有这一段 = 不推送（全靠手工分发），心跳也不会跑。
[push]
client_cert = "/wist-cred/identity/cred-client.crt"
client_key = "/wist-cred/identity/cred-client.key"
ca = "/wist-cred/identity/ca-s.crt"
# 单次推送 / 探活的超时。渲染值来自 CRED_PUSH_TIMEOUT_SECONDS（跨区链路慢时调大）。
timeout_seconds = {{push_timeout_seconds}}

# ── 认证系统接入 ────────────────────────────────────────────────────────────
# `dir`：部署态种子目录，启动时导入一次（已有的注册表条目不覆盖）。
# `store_path`：注册表本体，**运行期可写**——页面新建认证系统就落这里。
# `ca_cert` / `ca_key`（CA-S）：运行期按 X 交上来的 **CSR** 签它的服务器证书。
#   必须与上面 `[push].ca` 是同一把，否则会签出自己认不了的证书（加载期拒启）。
# `client_ca`（CA-I 的公开证书）：交给 X 当信任锚，用来验 cred 的客户端证书。
[onboarding]
dir = "/wist-cred/identity/onboarding"
store_path = "/wist-cred/state/peers.json"
# 一次性接入券有效期；上限 3600（加载期强制）。
script_ttl_seconds = {{onboarding_ttl_seconds}}
ca_cert = "/wist-cred/identity/ca-s.crt"
ca_key = "/wist-cred/identity/ca-s.key"
client_ca = "/wist-cred/identity/ca-i.crt"
# 本栈声明的「认证系统 → 材料目录」（`CRED_PEER_DIRS`）：接入命令据此预填 `--dir`。
# 格式：逗号分隔的 `name=目录`；只补空 —— 页面里存过的值优先。
peer_dirs = "{{{peer_dirs}}}"
# 签给 X 的服务器证书有效期（90d）。
peer_cert_ttl_seconds = {{peer_cert_ttl_seconds}}
# 心跳间隔：周期性地用 mTLS 探每个认证系统的 /healthz。
# 「能握手」比「能 ping 通」有意义得多——证书过期、链不对、时间偏都会在这里暴露。
# 0 = 关闭（页面会一直显示"未知"）。
heartbeat_seconds = {{heartbeat_seconds}}
