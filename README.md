# wist-cred-stack

凭据服务 `wist-cred` + 管理页面 `wist-cred-web` 的一站式部署栈（gops）。

> 设计口径：`wist-design/doc/design/foundation/auth-token-verification.md`
> （D15 签发独立在计算区、D17 人机面的验证归产品自己、S1/S3 的 listener 与 peer 约束）。

## 拓扑

```text
        浏览器
              │ HTTPS
              ▼
      web（nginx，容器内 443）        ← 宿主发布 ${WEB_BIND_IP}:${WEB_HOST_PORT}
              │   只做 TLS / 静态 / 反代，**不做认证**
              │ http://<cred>:8443     ← 只走专用 docker 网络
              ▼
      cred（wist-cred，容器内 8443）   ← **不对宿主发布任何端口**
              │   页面在这里登录：口令 → Authorization: Bearer → cred 自己验
              └── /wist-cred/state/credentials.db（只存 sha256 摘要）
```

**为什么 cred 不发布端口**：它的入站是 plain HTTP + peer IP 白名单（S3），
TLS 在 web 终止。两者在专用网段（默认 `172.28.90.0/24`）里钉死 IP，
`trusted_peers` 才写得住（只允许 web 的地址）。

## 起栈

```sh
# 1) 改现场值（不要改 sys/setting/vars.yml）
#    ops-prj 的 values/wist-cred-stack/sys_value.yml：
#      WEB_DOMAIN: cred.<zone>
#      WEB_BIND_IP: <内网网卡或 127.0.0.1>

# 2) 页面口令（**运维提供**，只在密钥文件里；新站点最容易漏的就是这一步）
#    Linux 一次性前置：容器以 gid 999 跑，部署账号要属于该组；.wist 用 setgid 继承
sudo usermod -aG 999 "$USER"        # 重新登录后生效；macOS / Docker Desktop 可跳过
mkdir -p .wist && chmod 2770 .wist
printf 'cred_web_password: "%s"\n' "$(openssl rand -hex 12)" > .wist/sec-value.yml
chmod 640 .wist/sec-value.yml        # 属组 = 容器 gid（999）
gops sec fix                         # 按 sys-prj.yml 的 secrets.mode 收敛一次
# → 打开页面要输的就是上面那串（没有用户名，就一个口令）

# 3) 变量解析 + 渲染（localize 会检查口令有没有来源）
gops sys update
gops sys localize

# 4) 起
gops run start
```

第一次 localize 会生成：

| 产物 | 说明 |
|---|---|
| `identity/cred/server.{crt,key}` | 入口 nginx 的站点身份（自签；换正式证书直接覆盖文件） |
| `configs/cred/wist-cred.toml` | cred 运行配置（由 `sys/configs/cred/wist-cred.toml.tpl` 渲染；口令位只写占位符） |
| `configs/web/nginx.conf` | 入口配置（由 `sys/configs/web/nginx.conf.tpl` 渲染；**不做认证**） |

### 人怎么进页面：登录框 + 口令由 cred 自己验

与服务端签发的 token 无关 —— 它管的是**谁能打开这个页面**，不是“程序拿什么调 API”。

```text
.wist/sec-value.yml          # 0600、不入库、不进交付包（sys-prj.yml 的 ignore/protect）
  cred_web_password: "..."   # → SEC_CRED_WEB_PASSWORD
         │                              │
         │                              └─ cred 启动时展开 → sha256（明文当场丢掉）
         └─ gops sys localize 只检查它在不在（不写任何文件）

浏览器：打开页面 → 登录框输口令 → 存本标签页 → 请求带 Authorization: Bearer <口令>
```

- **验证在产品里**：`wist-cred` 的 `mode = "token"` 自己比对；入口 nginx 只做 TLS / 静态 / 反代，
  不写身份、不注入头 —— 权限处理不在反代那一层；
- **口令怎么查 / 怎么换**：`gops sec get --show cred_web_password`；换口令 = 改密钥 +
  `gops sys localize` + 重启 cred（配置里只有摘要，重算很快）；
- **文件权限是 0640、属组 = 容器 gid（999）**：cred 以 uid 999 运行，靠**属组**读密钥。
  Linux 上需要一次性前置：`usermod -aG 999 <部署账号>`，并让 `.wist` 用 setgid（2770）继承该组。
  `gops sec fix` 只改 mode、不改属组；声明与磁盘不一致时 `gops sec list` 会直接报错（fail-closed）。
- **缺密钥 = 起不来**：localize 失败并打印补密钥的命令；就算漏过去，cred 加载时会因占位符
  解不出来拒启 —— 不会静默成“空口令也能进”；
- **机器 / 排查用 curl**：`curl -H "Authorization: Bearer $(gops sec get --show cred_web_password)" ...`；
- **轮换 trust-bundle 签名钥**：`scripts/rotate-trust-bundle-key.sh`（生成 P-384 新钥 → 等各 peer 确认 keyset → 激活切换 → 复核 bundle 签发钥；`--help` 看参数）；
- **`/onboarding/`（取接入脚本、登记）本来就不要口令**：拿它的是机器，
  授权靠 URL 里那张一次性券 + peer IP 白名单。**那条 location 关掉了 access_log** ——
  券就是一把有期限的凭据，不能写进日志。

> 开发态（`./dev/svc.sh`）也是 `mode = "token"`，只是口令是本脚本写进 dev 配置的固定值
> （`DEV_PASSWORD`，默认 `dev-only-password`；vite 代理在页面没带口令时补上同一把）——
> **没有“免认证”的开发模式**：那个 `mode = "ingress"` 已在 cred 0.7.0 删除。

### 演示用的验证方（可选）

想在不接任何真实系统的情况下验证「推送 / 心跳 / 撤销」整条链路，开一个 demo peer：

```yaml
# values/<系统>/sys_value.yml（两个一起开，缺一个都不会起作用）
CRED_DEMO_PEER: peer-demo
CRED_DEMO_PEER_ROLES: read,investigation:run
COMPOSE_PROFILES: demo
```

```sh
gops sys localize      # 用 CA-S 签一张 SAN=peer-demo 的服务器证书 + 写种子
gops run start         # compose 把 peer-demo 一并拉起
docker compose --project-directory . -f sys/docker-compose.yml --profile demo build  # 首次需要构建镜像
```

它**不走一键接入**：证书在 localize 阶段就签好了（宿主生成，因为它是本栈自己的旁路服务），
种子 `identity/cred/onboarding/peer-demo/peer.json` 在 cred 启动时导入 —— 所以 cred 一启动
就知道往 `https://peer-demo:19443/...` 推。摘要表放在容器内，重启会丢，正好用来试 API 的「重推」。

关掉时记得把 `identity/cred/onboarding/peer-demo/` 一起删了，否则 cred 仍会把它当成一个系统。

## 开发态（本地跑，不进 docker）

```sh
./dev/svc.sh start          # 起 cred（:18443）+ web（:5174）
./dev/svc.sh status         # 三个组件 + 表里条目数 + 各系统
./dev/svc.sh token          # 创建一条凭据，打印明文（只此一次）
./dev/svc.sh verify <token> # 用 wist-auth 的**真实实现**验一条 token
./dev/svc.sh demo           # 签发 → 验证 → 撤销 → 再验证（一键闭环）
./dev/svc.sh logs web -f
./dev/svc.sh stop

./dev/svc.sh start web      # 只起页面（cred 得已经在跑）
./dev/svc.sh restart cred   # 改了 Rust 代码后重启后端
```

### 示例验证方（`wist-cred` 仓的 `examples/peer_example.rs`）

它是「一个服务怎么接入 cred」的样板：收 `register`/`revoke`、维护自己的摘要表、双向认证、心跳。
依赖走 crates.io 上已发布的 `wist-cred-peer`（不引本地 path），源码跟着 **`wist-cred`** 走：

| 形态 | 怎么来 |
|---|---|
| 容器（部署态） | `wist-cred:<tag>-example` 镜像（与 cred 同一次 release 产出），`COMPOSE_PROFILES=demo` 拉起 |
| 本机（开发态） | `cargo run --example peer_example`（在 `wist-cred` 源码目录） |

本栈**不构建镜像**：`peer-demo` 只引用 `${WIST_SPC}/wist-cred:${CRED_IMAGE_TAG}-example` ——
现场不需要 Rust 工具链，也不需要拉 docker.io 的基础镜像。

```sh
./dev/svc.sh start peer     # 开发态：建系统 peer-demo → 走一次接入命令拿证书 → 起 mTLS 服务（:19455）
./dev/svc.sh peer-check     # 签发 → 推给 peer → 本地验证 → 撤销 → 再验证
./dev/svc.sh status         # peer 的可联通状态
./dev/svc.sh logs peer -f
./dev/svc.sh stop peer
```

它不默认随 `start` 启动：需要先建系统、跑一次接入命令，不适合当默认组件。
材料落 `dev/.run/peer/`（含本机私钥，与 `/identity` 一样不入库）。

**页面在 <http://127.0.0.1:5174>**；`http://127.0.0.1:18443/` 只会返回一份自述 JSON。

dev 态也只走 `mode = "token"`：口令是 `dev/svc.sh` 写进 dev 配置的固定值
（`DEV_PASSWORD`，默认 `dev-only-password`）；vite 代理只在页面**没带**口令时补上这一把，
所以登录框 / 错口令 / 401 在 dev 里仍然是真的。
凭据表落 `dev/configs/state/`，与发布态互不影响。

依赖同级仓库（可用 env 覆盖）：

| env | 默认 |
|---|---|
| `WIST_CRED_SRC` | `../../wist/wist-cred` |
| `WIST_CRED_WEB_SRC` | `../../wist/wist-cred-web` |
| `WIST_AUTH_SRC` | `../../wist/wist-auth` |
| `DEV_ADDR` | `127.0.0.1:18443` |
| `WEB_PORT` | `5174` |
| `DEV_PASSWORD` | `dev-only-password`（dev 页面口令） |

## 两条约束不是文案，是启动期会拦的

| 约束 | 会在哪里被拦 |
|---|---|
| `listen_addr` 不能是 `0.0.0.0` / `[::]`（S1） | `wist-cred` **加载配置时直接退出** |
| `mode = "token"` 时没有 `admin_password` | 同上 |
| 对端不在 `trusted_peers` | 每个请求 `401 untrusted_peer` + 告警 |

所以 `configs/cred/wist-cred.toml` 里的 `listen_addr` 必须是容器在 `crednet` 里的私网 IP，
容器 IP 变了（比如改了 `CRED_NET_SUBNET` / `CRED_IP`）就要重新 localize。

## 备份与恢复

备份对象由 `sys-prj.yml: backup` 声明（`configs` + `identity/cred`）：
后者包含 `issuer-roots.json`、`signing/roots/*.key`、`issuer-keys.json` 与 signing / trust-bundle 私钥。
自动 root 轮换后这些文件是当前信任链的唯一来源，不能只靠 bootstrap `issuer-root.key` 重建。

```bash
cd wist-cred-stack
gops sys backup                    # 默认写 ../wist-cred-stack-backup-<时间戳>.tar.gz，保留最近 10 份
gops sys restore --latest --list   # 只列归档条目
gops sys restore --latest --dry-run
gops sys restore --latest          # 恢复后自动对齐 bind 挂载权限
```

归档含私钥/凭据条目时命令会点名提示，请离机安全保管。恢复后 cred 启动会校验 root state、
keyset 签名与当前 root 公钥；校验失败不要删除 `issuer-keys.json` 重新初始化，先从备份恢复。

## 阶段与边界

| 项 | 状态 |
|---|---|
| 入口认证 | 在**产品里**：页面登录框（`wist-cred-web`）→ 口令带在 `Authorization: Bearer` 上 → `wist-cred` 自己验（`mode = "token"`，配置只存 sha256）。nginx 只做 TLS / 静态 / 反代；将来接用户中心 / 钉钉只换 cred 的认证分支（`mode = "oidc"`），页面不动 |
| 签发 → 验证方推送 | **已实现**：签发后按认证系统的收数地址推送摘要（mTLS，双向证书），失败可重推；地址来源有两个：部署登记（建系统 / `CRED_PKI_PEERS`，可选）或**对端自注册时上报**（`cred-peer` 0.3+ 的初始化页，随一次性券）。没地址的系统显示 `no_endpoint`，接入会被拒（`endpoint_required`，券不烧） |
| 存储 | 单文件 JSON（`configs/cred/state/credentials.db`），无数据库 |
| 密钥 | 页面口令只在栈根 `.wist/sec-value.yml`（`cred_web_password`，配置里只展开成 sha256）；推送用的 CA-I 客户端证书在 `identity/cred/`（不进包） |

## 发布

打 `vX.Y.Z-alpha` tag 会触发 `.github/workflows/release.yml`：

1. **verify**：用入库的 `.env.example` 渲染 compose + `./dev/lint.sh` + `dev/tests/*.test.sh`；
2. **package**：`git archive` 出 `wist-cred-stack-<tag>.tar.gz`（只含 git 跟踪内容）；
3. **release**：发到 GitHub Release（现场 `gops prj import` / 自升级直接拉）；
4. **可选 COS**：配了 `COS_BUCKET` 时同步到对象存储。

本栈**不含任何二进制**：`wist-cred` / `wist-cred-web` / 示例验证方的镜像都由各自仓的流水线产出。

## 变量

全部在 `sys/setting/vars.yml`（产品默认值）；现场覆盖写 ops-prj 的 `values/wist-cred-stack/sys_value.yml`。

镜像源前缀叫 **`WIST_SPC`**（与 `wist-gateway-stack` 同名同义），值含命名空间：

```yaml
# 境外（默认）
WIST_SPC: ghcr.io/dayu-sec
# 国内走腾讯云 TCR
WIST_SPC: dy-sec.tencentcloudcr.com/cloud
```

> 旧名 `CRED_REGISTRY` 已废弃：gops 对 values 里的未知键是**静默接受**的，留着旧键只会让镜像
> 悄悄退回默认源。`scripts/init-cred.sh` 在 localize 时会直接失败并点名要改哪个键。

页面右上角的「wist-cred-stack」那一行不是变量，而是**栈根 `version.txt`**：compose 把它以只读
方式挂到 `/config/stack-version.txt`（`WIST_CRED_STACK_VERSION_FILE`），dev 则由 `dev/svc.sh`
直接给 `WIST_CRED_STACK_VERSION`。读不到时 `GET /api/v1/version` 不返回该字段，页面显示 `—`
—— 看到 `—` 先查这个挂载，不要去 values 里找开关。
