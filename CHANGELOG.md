# Changelog

## [0.7.17-beta] - 2027-01-02

与 `0.7.17-alpha` 内容相同，推进到 beta 通道（代码与制品内容无变化）。

## [0.7.17-alpha] - 2026-12-24

### 跟版：cred 0.13.0-alpha + cred-web 0.11.0-alpha

- `CRED_IMAGE_TAG` → `v0.13.0-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.11.0-alpha`；
- cred 0.13.0：集合定义表拉取与对账（`GET /api/v1/secret-schemas`、手动/自动拉取、
  `[secret_schema] allowed_peers` 默认仅接受主订阅者 `wist-center`，待填值/未声明视图）；
- cred-web 0.11.0：「资源订阅」集合定义面板与按定义创建、「资源管理」待填值占位与未声明提示；
- 无需新增 stack 配置，定义表来源默认已是 `wist-center`。

## [0.7.16-alpha] - 2026-12-24

### 修复

- 同步 `.env.example` 的 `CRED_IMAGE_TAG` / `CRED_WEB_IMAGE_TAG` 到 `v0.12.0-alpha` / `v0.10.0-alpha`，
  修复 `dev/tests/env-example-drift.test.sh` 校验失败（0.7.15-alpha 的发布 Verify 阶段因此未通过）。

## [0.7.15-alpha] - 2026-12-24

### 跟版：cred 0.12.0-alpha + cred-web 0.10.0-alpha

- `CRED_IMAGE_TAG` → `v0.12.0-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.10.0-alpha`。
- cred 0.12.0：安全资源托管（资源集合/条目/订阅者固化/X25519 信封加密/公钥心跳自动登记/持久化 outbox 重试与离线补推），
  `storage.secrets_path` 默认 `state/secrets.json`；
- cred-web 0.10.0：新增「资源订阅」「资源管理」页（集合与条目管理、按集合展示订阅者公钥、
  未上报公钥时按心跳状态区分提示）；
- `sys/configs/cred/wist-cred.toml.tpl` 新增 `storage.secrets_path = "/wist-cred/state/secrets.json"`；
  `dev/svc.sh` 支持 dev peer 的 secret store / 秘密监听与签名公钥回落。

## [0.7.14-alpha] - 2026-12-21

### 跟版：cred-web 0.9.1-alpha

- `CRED_WEB_IMAGE_TAG` → `v0.9.1-alpha`；`CRED_IMAGE_TAG` 保持 `v0.11.0-alpha`。
- cred-web 0.9.1：「信任证书」页新增「拉取证书」按钮，可向所有带收数地址的认证系统逐个手动拉取并汇总结果。

## [0.7.13-alpha] - 2026-12-21

### 跟版：cred 0.11.0-alpha + cred-web 0.9.0-alpha

- `CRED_IMAGE_TAG` → `v0.11.0-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.9.0-alpha`。
- cred 0.11.0：主动拉取认证系统的信任证书（启动/心跳 revision 变化/周期/手动），落到候选供管理员启用；
  新增 `[trust].pull_interval_seconds` 与 `POST /api/v1/peers/{name}/trust-anchors/pull`；
  服务侧上报允许无 SAN 的 CA。
- cred-web 0.9.0：认证系统页支持「立即拉取证书」与拉取状态；「信任锚」更名为「信任证书」；
  修复信任证书表格与根密钥摘要区布局；拉取失败改为友好提示。
- 新增 `CRED_TRUST_PULL_INTERVAL_SECONDS`（默认 300），`wist-cred.toml` 模板与 `init-cred.sh` 落到
  `trust.pull_interval_seconds`；0 = 关闭后台自动拉取（仍可手动触发）。

## [0.7.12-alpha] - 2026-12-21

### 跟版：cred-web 0.8.0-alpha

- `CRED_WEB_IMAGE_TAG` → `v0.8.0-alpha`；`CRED_IMAGE_TAG` 保持 `v0.10.6-alpha`。
- cred-web 0.8.0：新增「信任锚」页与「认证系统」页按系统展开上传的公钥（查看 PEM、启用/停用）；
  引入 Vitest + Testing Library 前端测试框架。

## [0.7.11-alpha] - 2026-12-21

### 跟版：cred 0.10.6-alpha

- `CRED_IMAGE_TAG` → `v0.10.6-alpha`；`CRED_WEB_IMAGE_TAG` 保持 `v0.7.5-alpha`。
- cred 0.10.6 不再构建/推送 `-example` 示例验证方镜像（`wist-cred-example` 二进制仍在 release tarball）。
  部署栈的 `peer-demo` 仅在使用旧 tag 镜像时可启；本栈默认不启用 demo。

## [0.7.10-alpha] - 2026-12-21

### 跟版：cred 0.10.5-alpha + cred-web 0.7.5-alpha（异步轮换 review 修复）

- `CRED_IMAGE_TAG` → `v0.10.5-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.7.5-alpha`。
- cred 0.10.5：续跑保留 removed_roots、新轮换开始清旧错误；补并发/定时互斥/持久化测试。
- cred-web 0.7.5：修复启动后首次刷新的竞态（误判完成）与失败提示残留。
- `scripts/rotate-issuer-root.sh --finalize`：等待上限改为 `TIMEOUT*2 + 60`（两阶段各可等 timeout）；
  首次 GET 先查再 sleep；`root_rotation_running` 判定改用 grep（macOS sed 不支持 `\|`）。
- 新增脚本测试：轮询 GET 带口令、后台持续 running 时超限退出。

## [0.7.9-alpha] - 2026-12-21

### 跟版：cred 0.10.4-alpha + cred-web 0.7.4-alpha（手动轮换异步化）

- `CRED_IMAGE_TAG` → `v0.10.4-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.7.4-alpha`。
- cred 0.10.4：`POST /api/v1/issuer-keys/rotate-root` 改为异步任务（立即 202，后台执行；
  `GET /api/v1/issuer-keys` 新增 `root_rotation_running`；并发返回 409 `root_rotation_in_progress`）。
- cred-web 0.7.4：「手动轮转」异步启动并轮询进度/结果。
- `scripts/rotate-issuer-root.sh --finalize`：POST 202 后轮询 `GET /api/v1/issuer-keys` 直到
  `root_rotation_running=false`，再输出完成/未完成（不再受入口 nginx 60s 超时影响）。

## [0.7.8-alpha] - 2026-12-21

### 跟版：cred-web 0.7.3-alpha

- `CRED_WEB_IMAGE_TAG` → `v0.7.3-alpha`；`CRED_IMAGE_TAG` 保持 `v0.10.3-alpha`。
- cred-web「根密钥」页说明改为可复制代码框（加 root / 收缩 / 自动轮换）。

## [0.7.7-alpha] - 2026-12-21

### 跟版：cred-web 0.7.2-alpha

- `CRED_WEB_IMAGE_TAG` → `v0.7.2-alpha`；`CRED_IMAGE_TAG` 保持 `v0.10.3-alpha`。
- cred-web「根密钥」页新增「增加 root 公钥」（`POST /api/v1/issuer-keys/roots`）与「手动轮转」（`POST /api/v1/issuer-keys/rotate-root`，带二次确认）。

## [0.7.6-alpha] - 2026-12-21

### 变更

- `scripts/rotate-issuer-root.sh` 默认只增加 root 公钥（等价 `--add-only` / `POST /api/v1/issuer-keys/roots`）：
  不检查 peer、不等确认、**不移除旧 root**。
- 完整轮换（加新 root → 等依赖 keyset 的认证系统确认 → 收缩到只信新 root）需显式传 `--finalize`。
- `--add-only` 仍可显式传入（与默认等价，兼容旧用法）。

## [0.7.5-alpha] - 2026-12-21

### 跟版：cred 0.10.3-alpha + cred-web 0.7.1-alpha

- `CRED_IMAGE_TAG` → `v0.10.3-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.7.1-alpha`。
- cred 0.10.3：拆分「增加 root 公钥」与「收缩到新 root」——`POST /api/v1/issuer-keys/roots`
  只加新 root（旧/新双签 keyset），不检查 peer、不等确认；`rotate-root` 先加 root，
  收缩才要求依赖 keyset 的认证系统确认（不可达/未确认时保留双 root 的 pending）。
- `scripts/rotate-issuer-root.sh` 新增 `--add-only`：只增加新 root 公钥，不依赖认证系统配合；
  默认一键轮换仍为「加 root → 等确认 → 收缩」。
- cred-web 0.7.1：「根密钥」页补充增加 root 公钥的说明；有效期预设新增「10 年」
  （上限由 `CRED_MAX_TTL_SECONDS` / `CRED_BREAK_GLASS_TTL_SECONDS` 决定）。

## [0.7.4-alpha] - 2026-12-21

### 跟版：cred 0.10.2-alpha（重新发布，无行为变更）

- `CRED_IMAGE_TAG` → `v0.10.2-alpha`；`CRED_WEB_IMAGE_TAG` 保持 `v0.7.0-alpha`。
- cred 0.10.2 相对 0.10.1 无代码行为变更（仅为版本火车重新发布的 tag）。升级只需
  `gops sys localize` + `gops run start`。

## [0.7.3-alpha] - 2026-12-20

### 修复

- CI Verify 把下载的 `wist-pki` 预编译件通过 `WIST_PKI_BIN` 注入回归测试（沙箱会复制
  `scripts/` 到临时目录，原先只看仓库根 `bin/` 导致找不到 CLI）。

## [0.7.2-alpha] - 2026-12-20

### 打包

- 部署包内置 `wist-pki` 预编译件：`bin/<triple>/wist-pki`（`v0.2.1`，覆盖
  `x86_64-unknown-linux-musl` / `aarch64-unknown-linux-musl` / `aarch64-apple-darwin`），
  现场执行 `scripts/init-cred.sh` / `gen-pki.sh` / 轮换脚本时无需先装 Rust 或 `cargo install`。
- CI Verify 回归测试也改用同一份下载的 `wist-pki` 资产（不再 `cargo install`）。

## [0.7.1-alpha] - 2026-12-20

### 跟版：cred 0.10.1-alpha（修复 clippy 门禁失败）

- `CRED_IMAGE_TAG` → `v0.10.1-alpha`；`CRED_WEB_IMAGE_TAG` 保持 `v0.7.0-alpha`。
- CI Verify 在回归测试前安装固定版本的 `wist-pki` CLI（crates.io `0.2.0`），
  避免脚本测试因找不到 CLI 误报失败。

## [0.7.0-alpha] - 2026-12-20

### 跟版：cred 0.10.0-alpha + cred-web 0.7.0-alpha

- `CRED_IMAGE_TAG` → `v0.10.0-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.7.0-alpha`。
- 跟版 **trust bundle / issuer keyset / root 自动轮换与 P-384**：
  - cred 页面新增「根密钥」页，展示当前 root 状态与轮换记录；
  - 新增 `CRED_ISSUER_ROOT_ROTATE_DAYS`（默认 0 关闭），启用后由 cred 内置定时任务自动轮换 root；
  - 接入脚本与 PKI 生成统一使用 P-384（`wist-pki` CLI），新增 root 轮换/trust-bundle 开关/验证脚本与测试。
- **备份与恢复**：`sys-prj.yml: backup` 纳入 `identity/cred`（含 `signing/issuer-roots.json`、
  `signing/roots/*.key` 等），可用 `gops sys backup` / `gops sys restore --latest` 备份恢复。
- 栈配置文件清理：移除旧的多 root 目录挂载，`issuer_root_key` 仅作首次 bootstrap；
  更新 `sys/configs/cred/wist-cred.toml.tpl` 中的 trust-bundle 与轮换配置。

## [0.6.12-alpha] - 2026-12-14

### 跟版：cred 0.9.0-alpha（接入脚本写 roles + 只读 peer 信息）

- `CRED_IMAGE_TAG` → `v0.9.0-alpha`；`CRED_WEB_IMAGE_TAG` 不变（`v0.6.2-alpha`）。
- 接入脚本现在会把 `--roles` 落到 `cred.toml`，开开放面不必再开一张券重跑。
- 新增 `GET /enroll/{token}/peer`（券授权、不消耗）：接入前可直接核对收数地址 / 角色。
- 配置项与网络不变；升级只需 `gops sys localize` + `gops run start`。

## [0.6.11-alpha] - 2026-11-07

### 跟版：cred 0.8.2-alpha + cred-web 0.6.2-alpha（推送失败的错误形状）

- `CRED_IMAGE_TAG` → `v0.8.2-alpha`；`CRED_WEB_IMAGE_TAG` → `v0.6.2-alpha`。
- 凭据推送失败时，页面能分清「对方拒绝（改配置才好）」与「连不上（稍后重试）」：
  错误体改成 `code` / `retryable` / `fields` / `correlation_id`，页面只在可重试时给「重试」按钮。
- `enrollment_disabled`（本栈没配 CA）与本地签名失败不再被当成“可重试”。
- 诊断更省事：一次失败只记一行 `api error: … request_id=… category=… cause=…`，
  页面上的请求 id 与之对得上；未匹配路由 / 错误方法也返回同一个错误信封。
- 带明文令牌的响应（签发 201、推送失败 409/502）都带 `Cache-Control: no-store`。
- 配置项、网络、镜像数量都没变，升级只需 `gops sys localize` + `gops run start`。

## [0.6.10-alpha] - 2026-11-07

### 跟版：cred-web 0.6.0-alpha（中英切换 + 已发放凭据表格对齐）

- `CRED_WEB_IMAGE_TAG` → `v0.6.0-alpha`；`CRED_IMAGE_TAG` 保持 `v0.8.0-alpha`。
- 顶栏新增语言按钮（中文 ↔ English），选择记在浏览器本地（`localStorage`），
  日期时间也跟语言走；`document.title` / `<html lang>` 一起切。
- 「已发放凭据」表格改**定宽列**：英文文案下不再错位 / 折行；「用途」列第二行只留凭据 ID
  （完整的 `owner · id` 放在 `title` 里）。
- 纯 UI 变化：接口、配置项、镜像数量都不变，升级只需 `gops sys localize` + `gops run start`。


## [0.6.9-alpha] - 2026-11-06

### 跟版：cred-web 0.5.2-alpha（修复创建凭证后看不到令牌）

- `CRED_WEB_IMAGE_TAG` → `v0.5.2-alpha`；`CRED_IMAGE_TAG` 保持 `v0.8.0-alpha`。
- 修的是一个**会丢凭据**的体验问题：以前「凭据已创建」的令牌块渲染在页面最顶部，
  而表单在下方 —— 滚到表单处点「创建」时横幅正好在屏幕外，看起来像没反应，
  而明文只显示这一次。现在令牌块就在表单上方并自动滚进视野，已发放列表里对应行淡高亮。
- 纯 UI 变化：接口、配置项、镜像数量都没变，升级只需 `gops sys localize` + `gops run start`。

## [0.6.8-alpha] - 2026-11-06

### 跟版：cred-web 0.5.1-alpha（左栏拉满整页高，版本信息挪到侧栏底部）

- `CRED_WEB_IMAGE_TAG` → `v0.5.1-alpha`；`CRED_IMAGE_TAG` 保持 `v0.8.0-alpha`。
- 页面上的变化（纯 UI，不涉接口）：认证系统左栏改成拉满整页高的侧栏，底部固定
  「＋ 新建认证系统」与三个版本号（`wist-cred-web` / `wist-cred` / `wist-cred-stack`）；
  顶部只留刷新 / 退出。另外**去掉了 `<760px` 的窄屏降级**（侧栏变横条那套）——
  这一页现在按桌面宽度设计，窗口变窄时保持两栏。
- 升级只需 `gops sys localize` + `gops run start`；接口、配置项、镜像数量都没变。

## [0.6.7-alpha] - 2026-11-06

### 跟版：cred 0.8.0-alpha（可删认证系统）+ cred-web 0.5.0-alpha（页面按系统组织）

- `CRED_IMAGE_TAG` → `v0.8.0-alpha`、`CRED_WEB_IMAGE_TAG` → `v0.5.0-alpha`。
- 页面：「已接入」每个系统多了「删除」（二次确认 + 要求原样输入系统名）；
  「访问凭证」页改成左列选系统、右边只为它签发与查看。
- **删除是永久的，而且对种子系统也生效**：cred 把删掉的名字记在 `state/peers.json` 的墓碑里，
  所以本栈 `identity/cred/onboarding/<name>/` 那些只读种子**重启后也不会再导入回来**。
  想让它回来：在页面用**同名**重新建一个（会清掉墓碑），或手工清 `state/peers.json` 里的墓碑；
  重新 `localize` 不会把它“复活”（这是故意的，否则删除等于没删）。
- **删除不吊销已签发的凭据**：那套系统名下已有的 token 仍然有效到到期 —— 要停用得在
  「访问凭证」里逐条撤销。确认框里会把这个条数写出来。
- 升级无需额外动作：`gops sys localize` 换镜像 tag，`gops run start` 重建两个容器。

## [0.6.6-alpha] - 2026-11-06

### 跟版：cred-web 0.4.3-alpha（角色色系 / 左栏菜单 / 凭据按系统汇总）

- `CRED_WEB_IMAGE_TAG` → `v0.4.3-alpha`；`CRED_IMAGE_TAG` 保持 `v0.7.0-alpha`。
- 页面上的变化（纯 UI，不涉接口）：角色 chip 按色系区分（admin 紫 / read 蓝 / write 绿 /
  investigation:run 琥珀，其余按名字稳定散列；避开红/玫红 —— 那是「已撤销 / 出错」的语义色）；
  角色（多选）与有效期（单选）在形状上也分开（大圆 chip vs segmented 横条）；
  「新建访问凭证」改成「认证系统菜单 + 字段」两栏；「已发放凭据」按认证系统汇总，
  明细默认收起、点开才铺。
- 无需 localize 之外的任何动作：接口、配置项、镜像数量都没变。

## [0.6.5-alpha] - 2026-11-06

### 跟版：cred 0.7.0-alpha（删除了 `mode = "ingress"`）

- `CRED_IMAGE_TAG` → `v0.7.0-alpha`；`CRED_WEB_IMAGE_TAG` 保持 `v0.4.2-alpha`
  （页面这一版无需变化：它已经只走 `Authorization: Bearer`）。
- **本栈无感**：`sys/configs/cred/wist-cred.toml.tpl` 一直是 `mode = "token"`，
  nginx 也从不注入身份头；删掉的那个模式只存在于开发态与手写配置里。
- 开发态跟着改：`dev/svc.sh` 生成的配置现在是 `mode = "token"` + `DEV_PASSWORD`
  （默认 `dev-only-password`），`check-onboarding.sh` / `check-peer-health.sh` 改用 Bearer。
- 升级注意：如果现场**自己**改过 `configs/cred/wist-cred.toml`（或从旧文档拷过配置），
  里面还写着 `mode = "ingress"` / `ingress_header` 的话，cred 0.7.0 **拒绝启动**并会说清
  原因 —— 删掉这两行、确认 `mode = "token"` + `admin_password = "${SEC_CRED_WEB_PASSWORD}"` 即可。
  另外 401 码 `untrusted_ingress_peer` 已改名 `untrusted_peer`（页面不解析它，自建告警要跟）。

## [0.6.4-alpha] - 2026-11-06

### 跟版：cred 0.6.3-alpha（删除了改接入落点的接口）

- `CRED_IMAGE_TAG` → `v0.6.3-alpha`；`CRED_WEB_IMAGE_TAG` 保持 `v0.4.2-alpha`
  —— 删掉的 `POST /api/v1/peers/{name}/setup` 正是页面 0.4.2 已经不再调的那条，
  两边这一版是配好的。
- 本栈不依赖它：接入落点一直是由**种子 / `CRED_PEER_DIRS`** 给的（`gen-pki.sh` 写
  `identity/cred/onboarding/<name>/peer.json`），所以没有脚本要改。
- 升级注意：如果有自定义脚本在 curl 这条路由（改材料目录 / `config_path` / `restart_cmd`），
  它会开始拿 404 —— 把值写进种子里的 `peer.json`，或在新建时给（新建接口不收这三个字段，
  只能靠种子）。

## [0.6.3-alpha] - 2026-11-06

### 新增：把部署栈版本交给 cred（页面右上角的三个版本号）

- cred 服务多两项：`WIST_CRED_STACK_VERSION_FILE=/config/stack-version.txt`，以及只读挂载
  `./version.txt:/config/stack-version.txt` —— 页面上的「wist-cred-stack」那一行由此得到
  （与 gateway 同一套取值规则：环境变量优先、其次文件，读不到就不返回该字段）。
- `./dev/svc.sh` 起 cred 时直接用栈根的 `version.txt` 设 `WIST_CRED_STACK_VERSION`，
  本地也能看到三层版本。
- 跟版（发布时同步 `sys/setting/vars.yml` 的默认 tag）：`CRED_IMAGE_TAG` → `v0.6.2-alpha`、
  `CRED_WEB_IMAGE_TAG` → `v0.4.2-alpha`。**先升栈再升服务是安全的**：旧 cred 忽略这两项，
  只是页面上的栈版本显示 `—`。

## [0.6.2-alpha] - 2026-11-05

### 跟版：cred-web 0.4.0-alpha

- `CRED_WEB_IMAGE_TAG` → `v0.4.0-alpha`：接入面板把**券单独显示并复制**，
  `join.sh` 命令收进可折叠区（自注册才是主路径）。
- `CRED_IMAGE_TAG` 不动（`v0.6.1-alpha`）：本版不需要 cred 一起发 ——
  web 从 `/enroll/{券}/join.sh` 里取券，不依赖新字段。

## [0.6.1-alpha] - 2026-11-05

### 跟版：cred 0.6.1-alpha

- 只跟镜像 tag：`CRED_IMAGE_TAG` → `v0.6.1-alpha`（cred 本版无功能变更，只是一处
  `endpoint` 字段的注释修正 —— 与已删除的 `--advertise` 区分开）。
- `CRED_WEB_IMAGE_TAG` 保持 `v0.3.0-alpha`（web 无改动，不重发）。

## [0.6.0-alpha] - 2026-11-05

### 跟版：cred 0.6.0（自注册接线）；种子里的收数地址回到可选

- `CRED_IMAGE_TAG` → `v0.6.0-alpha`（新增 `GET /enroll/{券}/bundle`；建系统可只给名称；
  接入时上报的地址在券校验后只补空）。
- `scripts/gen-pki.sh`：`CRED_PKI_PEERS` 的第三个字段（地址）**不再强制**——
  对端自己的初始化页会带着部署渲染好的地址上报。没地址时只提示，不报错。
- 地址仍只接受 `https://`（推送走双向 TLS）。
- `.env.example` 跟 `sys/merged_vars.yml` 同步。

升级注意：栈内服务的接入现在可以走**自注册**：对端（cred-peer 0.3+）首次启动时
填 cred 的注册入口 + 一次性券 + setup code，地址由那个服务的部署配置渲染，无需人从
compose 里抄端口。未就绪前它显示 `no_endpoint`，接入会被拒（券不烧）。

## [0.5.0-alpha] - 2026-11-05

### 变更（破坏性）：收数地址必须在部署时给（跟版 cred 0.5.0 / cred-web 0.3.0）

接入脚本里的 `--advertise` / `--manual` 已删除。地址是**部署登记的事实**：

- `CRED_PKI_PEERS` 的第三个字段（`name=host=https://…`）**必填**：
  `gen-pki.sh` 缺地址直接报错退出（不再只告警）。它写进 `peer.json`，cred 启动时导入。
- `CRED_IMAGE_TAG` → `v0.5.0-alpha`，`CRED_WEB_IMAGE_TAG` → `v0.3.0-alpha`。
- 页面新建认证系统变成「名称 + 收数地址」；命令面板不再问地址。
- `.env.example` 跟 `sys/merged_vars.yml` 同步（两个 tag + `CRED_PKI_PEERS`）。

升级注意：
1. 先在 `sys/setting/vars.yml` 给 `CRED_PKI_PEERS` 补上地址，再 `gops sys update` —— 
   否则 `gen-pki.sh` 会在 localize 阶段直接失败（这是有意的：没地址的系统推不了、探不了，
   也不允许接入）。
2. 已在注册表里的系统**不会**被种子覆盖：如果它原本就没地址，升级后显示红标「缺收数地址」，
   在页面上补一次即可（不用重新接入）。

## [0.4.19-alpha] - 2026-11-05

### 修复：页面给的接入命令跑不通（漏了 `--advertise`）

0.4.18 跟的 cred-web 0.2.9 把「没有收数地址」标成了错误，但「接入命令」面板
**没有地方填地址**，生成的命令里也就没有 `--advertise` —— 而 cred 0.4.17 已经不再默许空地址。
结果：面板给出的命令在任何机器上都会被拒跑，重试也只会看到同一个红标。

- `CRED_WEB_IMAGE_TAG` → `v0.2.10-alpha`：面板新增「收数地址」输入，拼进命令；
  已登记的预填，「保存为默认」写回注册表（地址一存下来就开始心跳）。
- `CRED_IMAGE_TAG` 不变（仍 `v0.4.17-alpha`）：后端没有功能变化。

升级后：给没有地址的系统签命令时，面板会要求先填地址（或让对方显式 `--manual`）。

## [0.4.18-alpha] - 2026-11-05

### 跟版：cred 0.4.17 / cred-web 0.2.9（没有收数地址不再是静默的 unknown）

- `CRED_IMAGE_TAG` → `v0.4.17-alpha`：新增 `no_endpoint` 状态，接入脚本不再默认退化。
- `CRED_WEB_IMAGE_TAG` → `v0.2.9-alpha`：页面红标「缺收数地址」，可就地补地址。
- `scripts/gen-pki.sh`：`CRED_PKI_PEERS` 里没写第三个字段（`=https://…`）时，
  部署阶段就告警并给出写法；不要把“没地址”留到接入那一刻才发现。
- `.env.example` 跟 `sys/merged_vars.yml` 同步（两个 tag）。

升级注意：升级后，没有收数地址的认证系统会从「未探测」变成红标「缺收数地址」。
这是同一个事实被看见了，不是新故障——在页面上补上地址（`POST /api/v1/peers/{name}/endpoint`）即可，
不用重新接入。

## [0.4.17-alpha] - 2026-11-04

### 修复：`peer_dirs` 渲染时被 HTML 转义（`=` → `&#x3D;`）

0.4.16 的模板写成了 `{{peer_dirs}}`。handlebars 的 `{{ }}` **默认 HTML 转义**，
于是 `/` 还好、`=` 直接变成 `&#x3D;`：

```toml
peer_dirs = "wist-center&#x3D;./identity/center/cred"   # 错
```

看起来“很像配了”，实际 cred 会把 `wist-center&#x3D;./identity/center/cred` 当成一个名字去解析。

- 模板改成 `{{{peer_dirs}}}`（与 `wist-center-stack` 的 nginx 模板同一个写法：原始值）。
- `dev/tests/peer-dirs.test.sh` 从“模板里有占位符”改成**连写法一起钉**：必须是三花括号，
  单花括号直接红 —— 这类转义错用肉眼看看不出来。

镜像不变（仍 `v0.4.16-alpha`）。

## [0.4.16-alpha] - 2026-11-04

### 新增：`CRED_PEER_DIRS` —— 由本栈声明各认证系统的材料目录

接入命令在**对方的栈**里跑，落点取决于那个栈的目录布局（`identity/center/cred` 这种
名字和 peer 名对不上的很常见），猜不出来 —— 猜错就落在消费方不看的地方，而券已经烧了。

```yaml
CRED_PEER_DIRS: wist-center=./identity/center/cred,wist-ingest=./identity/ingest/cred
```

- 渲染进 `cred.toml` 的 `[onboarding] peer_dirs`（cred 0.4.16 开始支持）；
- cred 启动时**只补空**地填进注册表 —— 页面上存过的值优先，重启不会改回去；
- 格式错（忘写 `=目录` / 名字空 / 重复 / 含换行）在 **`gops sys localize` 阶段**就失败；
- 不声明 = 保持旧行为（脚本自己取默认）。

新增 `dev/tests/peer-dirs.test.sh`（9 项）：合法值进渲染值、四种坏格式被拒、
空值渲染为空串、value.json 仍是合法 JSON、模板确实用上了占位符。

> 升级注意：`CRED_IMAGE_TAG` 必须与它一起升（`peer_dirs` 对旧版 cred 是未知字段，会拒启）。

### 变更：跟版 cred 0.4.16（材料目录归一 + 收数地址归一化）

- `CRED_IMAGE_TAG` → **`v0.4.16-alpha`**，`CRED_WEB_IMAGE_TAG` 仍 `v0.2.8-alpha`。
- **接入命令自带 `--dir`**：页面里从下拉选（已用过的排前面）、存为认证系统的属性，
  签发时同时烘进脚本 —— `curl … | bash` 裸跑也能落对位置。
- **收数地址归一化**（cred 0.4.12/0.4.13）：只填 origin 时心跳是绿的，
  但推送是 `POST` 到地址**原样** → 每条都 404。现在四条写入口自动补收数路径，
  旧存储启动时迁移；推送 404 的报错会点名原因。

## [0.4.15-alpha] - 2026-11-04

### 变更：跟版 cred 0.4.15 / cred-web 0.2.8（材料目录成为认证系统的属性）

- `CRED_IMAGE_TAG` → **`v0.4.15-alpha`**，`CRED_WEB_IMAGE_TAG` → **`v0.2.8-alpha`**（demo peer 同包 `-example` 跟 cred 走）。
- **接入命令自带 `--dir`，且落点/角色都是可选组合**：部署栈里脚本的默认目录一定会被护栏拦下，
  而正确落点只有操作者知道。现在页面里从下拉选（已用过的排前面）、存为认证系统的属性，
  签发时同时烘进脚本 —— `curl … | bash` 裸跑也能落对位置。
- **收数地址归一化**（cred 0.4.12/0.4.13）：只填 origin（`https://host:3103`）时心跳是绿的，
  但推送是 `POST` 到地址**原样** → 每条都 404。现在四条写入口都会**自动补收数路径**，
  旧存储启动时迁移；推送 404 的报错会点名原因。
- 无需改现场配置；升级只换镜像 tag。

## [0.4.14-alpha] - 2026-11-04

### 变更：跟版 cred 0.4.12（收数地址归一化）

- `CRED_IMAGE_TAG` → **`v0.4.12-alpha`**（前端不动，仍 `v0.2.6-alpha`；demo peer 同包 `-example` 跟着动）。
- cred 0.4.12 修了一个会让推送**静默失败**的坑：收数地址只填 origin（`https://host:3103`）时，
  心跳是绿的（探活走 `origin + /healthz`），但推送是 `POST` 到地址**原样** → 每条都 404。
  现在三条写入路径（新建系统 / 接入上报 / 改收数地址）都会**自动补上收数路径**，
  已有存储里的旧值也会在启动时迁移；推送 404 的报错会点名原因。
- 无需改现场配置；升级只换镜像 tag。

## [0.4.13-alpha] - 2026-11-04

### 变更：跟版 cred 0.4.11（接入链路补端到端测试）

- `CRED_IMAGE_TAG` → **`v0.4.11-alpha`**（前端不动，仍 `v0.2.6-alpha`；
  demo peer 是同包 `-example`，跟着一起动）。
- cred 0.4.11 把「接入脚本」纳入**真跑**的端到端测试：起真 CA + 真 HTTP 服务，
  `curl` 取 `join.sh`、`bash` 执行，再核对落盘材料与 `cred.toml`。
- 修掉一处**静默失败**：bash 3.2 在有 EXIT trap 时，`set -u` 中途中断会以
  **退出码 0** 收场（脚本崩了却报成功）。现在用显式完成标记兜底，
  只有正常结束 / `die` / `--help` 才允许 0。
- 无需改现场配置；升级只换镜像 tag。

## [0.4.7-alpha] - 2026-11-03

### 变更：镜像源变量改名 `CRED_REGISTRY` → `WIST_SPC`

与 `wist-gateway-stack` **同名同义**：wist 系列镜像共用一个源前缀（值含命名空间）。

```yaml
WIST_SPC: ghcr.io/dayu-sec                    # 境外（默认）
WIST_SPC: dy-sec.tencentcloudcr.com/cloud     # 国内 TCR
```

- `sys/docker-compose.yml` 三处镜像引用、`.env.example`、`sys/merged_vars.yml` 一并跟改。
- **升级注意**：现场如果在自己 `values/<系统名>/sys_value.yml` 里覆盖了旧键，gops 会**静默接受**
  （旧键不再生效，镜像源默默退回 ghcr）。所以 `scripts/init-cred.sh` 增加了改名守卫：
  检测到 `CRED_REGISTRY` 仍在环境里就直接失败，并点名要改成 `WIST_SPC`。
- 新增 `dev/tests/vars-rename-guard.test.sh`（旧键拦住 / 不带旧键通过 / 三个文件里不得再出现旧名）。

## [0.4.6-alpha] - 2026-11-03

### 变更：跟版 cred 0.4.4（修正接入提示的语法）

- `CRED_IMAGE_TAG` → **`v0.4.4-alpha`**（前端不动，仍 `v0.2.3-alpha`）。
- 手动补参数时必须 `curl … | bash -s -- --config <file>`；正常路径是在页面「接入命令」面板里
  填接入落点，命令自带、不用参数。

## [0.4.5-alpha] - 2026-11-03

### 变更：跟版 cred 0.4.3 / cred-web 0.2.3

- `CRED_IMAGE_TAG` → **`v0.4.3-alpha`**，`CRED_WEB_IMAGE_TAG` → **`v0.2.3-alpha`**。
- 接入脚本可自带 `--config` / `--restart`：落点存在认证系统上（页面「接入命令」面板里填），
  签发时烘进脚本。**栈部署的服务（center / ingest）仍不要填** —— 它们的配置由本栈模板渲染。

## [0.4.4-alpha] - 2026-11-03

### 变更：把「写死的值」变成变量（对齐 `wist-gateway-stack` 的取值口径）

- **时区真的接线了**。`TZ` 以前只是一个变量：compose 不设 env、也不挂数据，所以它一次都没生效过。
  新增 `scripts/init-timezone.sh` + `TZ_RUNTIME_DIR`：localize 把宿主当前时区的 zone 文件
  复制进栈内，三个容器都用 `TZ=:/etc/tz-runtime/localtime` 读它 ——
  不挂宿主 `/etc/localtime`（会让 `gops sys perms` 去改系统文件权限），
  也不只写 `TZ=<zone 名>`（镜像没 tzdata 时 glibc 静默回 UTC）。与网关栈同一套做法。
- **`CRED_PUSH_TIMEOUT_SECONDS`**（默认 10）：渲染到 `[push].timeout_seconds`。
  跨区部署（互联网区 → 计算区）链路慢时调大；心跳是串行探的，调太大也会拖慢一轮。
- **`gops sys perms --apply` 进 localize 流程**。`sys-prj.yml` 早就声明了 `perms.services.cred`，
  流程注释也写着“随后由 `gops sys perms` 归位”，但**实际没有这一步** ——
  Linux 上新部署时 `configs/cred/state` 会停在部署账号名下，cred（999:999）写不进去。

### 修复：`.env.example` 漂移

- 它还钉着 `v0.3.0-alpha` / `v0.2.0-alpha`（落后两个发布）—— `gops sys update` **不会**重写它。
  已同步到当前值，并新增 `dev/tests/env-example-drift.test.sh` 逐键对比 `sys/merged_vars.yml`，
  以后再忘就不会静默漂了。

### 新增测试

- `dev/tests/init-timezone.test.sh`：产物是实体文件（非悬空链接）、二次跑幂等、
  未知 `TZ` 回落宿主 `/etc/localtime`、compose 真的把 `TZ` 与数据挂到容器。

## [0.4.3-alpha] - 2026-11-03

### 修复：接入登记打到 443（脚本里的地址丢端口）

- `CRED_IMAGE_TAG` → **`v0.4.2-alpha`**，`CRED_WEB_IMAGE_TAG` → **`v0.2.2-alpha`**。
- `sys/configs/web/nginx.conf.tpl`：`/enroll/` 的 `Host` 改为 `$http_host`（`$host` **不带端口**）。
  接入脚本里的登记地址是 cred 按 Host 拼的绝对地址，`$host` 会让它变成 `https://域名/enroll/…`，
  机器把 CSR 打到 443，拿到空体 404。
- `scripts/init-cred.sh` + `wist-cred.toml.tpl`：渲染 `[server].public_base_url`
  （`https://WEB_DOMAIN[:WEB_HOST_PORT]`，443 不写），配置优先于请求头。

### 升级注意

- 升完重新生成一条接入命令（旧券仍有效，但**旧脚本里的地址是错的**，重取即可）。

## [0.4.2-alpha] - 2026-11-03

### 修复：cred 容器起不来（`signing.key` 没挂）

- `0.4.0` 起 `[issue].signing_key` 是硬依赖，模板里写的是 `/wist-cred/identity/signing.key`，
  但 `sys/docker-compose.yml` **从来没挂过这个文件** —— cred 起来就报
  `read issue.signing_key /wist-cred/identity/signing.key: No such file or directory` 并重启循环。
- 补上只读挂载（与 CA-S 私钥同档，`0600`）。
- 升级提醒：**先 `gops sys localize` 再 `gops run start`** —— `localize` 会把缺的
  `identity/cred/signing.key` 补出来；直接 start 会让 docker 把不存在的源建成空目录。

## [0.4.1-alpha] - 2026-11-03

### 变更：接入面路径改名，入口白名单跟版

- `CRED_IMAGE_TAG` → **`v0.4.1-alpha`**，`CRED_WEB_IMAGE_TAG` → **`v0.2.1-alpha`**。
- `sys/configs/web/nginx.conf.tpl` 的免口令 location 从 `/onboarding/` 改为 `/enroll/`：
  机器面现在是 `GET /enroll/<券>/join.sh` + `POST /enroll/<券>/certificate`。
  旧的 `location /onboarding/` **不保留** —— 旧券寿命 ≤ 1h，升级窗口内失效可接受。
- 接入脚本不再要求 root（跟版 cred 0.4.1）：`dev/check-onboarding.sh`、`dev/check-peer-health.sh`
  里为了绕开 root 检查而伪造 `id` 的 shim 已删除。
- `dev/svc.sh` 同上；`./dev/svc.sh onboard` 打印的落点说明也同步更新。

### 升级注意

- cred 与 cred-web 两个镜像**同升**：新页面调新路径，旧后端只有旧路径。
- 已生成但尚未使用的接入命令会 404，回页面重新生成即可。

## [0.4.0-alpha] - 2026-11-03

### 新增：授权记录签名（跟版 cred 0.4.0）

- `CRED_IMAGE_TAG` → **`v0.4.0-alpha`**（旧版 `[issue]` 是 `deny_unknown_fields`，不跟版起不来）。
- `scripts/gen-pki.sh` 首次运行额外生成 `identity/cred/signing.key`（Ed25519）与公开的
  `signing.pub`（裸 32 字节 hex）；已存在不重签。
- `scripts/init-cred.sh` 在私钥存在但公钥缺失时补派生 `signing.pub`（demo peer 依赖它）。
- `sys/configs/cred/wist-cred.toml.tpl` 新增 `[issue].signing_key`：cred 对每条授权记录签名。
- 接入脚本同时下发 `issuer-signing.pub`；验证方的 `require_signature` 就是用它验。

### 升级注意

- **验证方要先升**（`wist-cred-peer 0.2`，先保持 `require_signature = false`），再升本栈，
  最后在验证方打开验签。
- 已接入的验证方需要重跑一次接入命令，补下 `issuer-signing.pub`。

## [0.3.3-alpha] - 2026-11-03

### 修复：新站点首次部署的引导路径

新导入的站点没有 `.wist/sec-value.yml`，`gops sys localize` 原本只回一句 gops 的
“声明了就必须存在”，不说该敲什么 —— 现场卡在这里时看不出下一步。

- `scripts/init-cred.sh` 先自己判文件在不在，不在就打印**可直接复制**的三段命令：
  属组前置（`usermod -aG 999` + `.wist` setgid）→ 生成 `cred_web_password` →
  `chmod 640` + `gops sec fix`。仍然**不**随机生成口令（会落终端/CI 日志）。
- 文件在但不合格（模式与 `secrets.mode` 不符等）时，把 **gops 的原文**透出来再补一句怎么修。
- README「起栈」第 2 步同步改成 0640 + 属组 + `gops sec fix`（之前写的还是过时的 `0600`）。
- 回归用例补充“引导提示必须包含 gops sec fix / cred_web_password / usermod -aG 999”。

## [0.3.2-alpha] - 2026-11-03

### 安全自查（三轮）修复

- **密钥文件改为 0640**（原 `0600`）：cred 以 uid 999 运行、靠**属组**读密钥，
  0600 在 Linux 上会让它读不到（fail-closed 但服务起不来）。与 `wist-center-stack` 同一口径；
  `gops sec list` 会在 mode 与声明不符时直接报错，`gops sec fix` 只改 mode、不改属组。
  **升级注意**：Linux 现场需 `usermod -aG 999 <部署账号>`，`.wist` 用 setgid（2770），
  然后 `gops sec fix`（或等 localize）把 mode 收敛到 0640。
- **`/onboarding/` 关掉 access_log**：一次性券在 URL 里，不能进日志（日志会落盘 / 被采集）。
- **`server_tokens off`**：不再在 `Server` 头 / 错误页透漏 nginx 版本。
- 删掉一条失效的 `auth_basic off`（入口早就不做 basic auth 了）。

### 已知与接受（不修）

- 页面口令**没有失败锁定**：它是部署方设置的 24 hex（≥96 bit），在线猜测不可行；
  401 风暴的来源（页面拿错口令轮询）已在协议上麦掉。
- `web` 容器仍是 **root**（nginx 官方镜像要绑 443）；与其它栈一致。
- crednet **不限制出网**：cred 需要向外推送摘要（mTLS 到各认证系统）。

## [0.3.1-alpha] - 2026-11-03

### 新增：本仓有了发布流水线（部署包 + GitHub Release）

以前只有 tag，没有制品 —— 对照 `wist-ingest-stack` 的 `release.yml` 补齐：

- **verify**：`docker compose --env-file .env.example config`（新增入库的 `.env.example`，
  用产品默认值）+ `./dev/lint.sh` + `dev/tests/*.test.sh`。
- **package**：`git archive` 出 `wist-cred-stack-<tag>.tar.gz`（只含 git 跟踪内容，无 --prefix）。
- **release**：发 GitHub Release（`generate_release_notes`）；配了 `COS_BUCKET` 时同步 JSON 到 COS。
- 新增 `dev/lint.sh`：与 `wist-gateway-stack` 同一条口径（`-S warning` + `SC2006` 两道）。
  顺手修了 `dev/check-peer-health.sh` 里一处 unicode 引号（SC1111）。

### 文档

- README：「阶段与边界」里两条过时描述（推送“未实现”、本服务“不持密钥”）按现状改写；
  新增「发布」一节（tag → verify/package/release）。

## [0.3.0-alpha] - 2026-11-03

### 组件跟版

- `CRED_IMAGE_TAG` → `v0.3.0-alpha`（`CRED_WEB_IMAGE_TAG` 仍是 `v0.2.0-alpha`，前端未变）。

### Changed：示例验证方不再由本栈构建

- `peer-demo` 改成引 **`${CRED_REGISTRY}/wist-cred:${CRED_IMAGE_TAG}-example`** ——
  示例验证方的源码已回到 `wist-cred` 仓（`examples/peer_example.rs`），镜像由那边的
  release 流水线一起产出。本栈删掉 `dev/peer-example/`、删掉 `build:` / `pull_policy: build`
  与 `PEER_RUST_IMAGE` / `PEER_RUNTIME_IMAGE` 两个变量。
- 原因：生态惯例是**一个镜像一个二进制**、**stack 只引 tag 不建镜像**；之前的实作还引入了
  docker.io 基础镜像、glibc 版本匹配这类与业务无关的故障面。
- 开发态不受影响：`./dev/svc.sh start peer` 会用 `wist-cred` 源码 `cargo run --example peer_example`。

### 升级注意

- demo peer 需要 `wist-cred` ≥ 0.3.0（那一版才发 `-example` 镜像）。
- 之前本地 build 过 `wist-cred-peer-example:local` 的机器可以删掉它。

## [0.2.0-alpha] - 2026-11-03

### 组件跟版

- `CRED_IMAGE_TAG` / `CRED_WEB_IMAGE_TAG` → `v0.2.0-alpha`（两个组件同版发布）。

### Changed

- **人机面的验证从入口 nginx 收回产品里**：页面有登录框（`wist-cred-web`），口令由
  `wist-cred` 自己验（`mode = "token"`）。入口 nginx 退回纯 TLS + 静态 + 反代。
  - `sys/configs/cred/wist-cred.toml.tpl`：`mode = "token"`，
    `admin_password = "${SEC_CRED_WEB_PASSWORD}"`（渲染物里永远只有占位符）；
    保留 `trusted_peers`（web 地址）当第二道锁。
  - compose：cred 挂 `.wist` 并设 `WIST_CRED_SEC_FILE`；web 删掉 htpasswd 挂载，
    nginx 不再做 `auth_basic`、不再注入 `x-wist-operator`。
  - `scripts/init-cred.sh`：不再生成 `configs/web/htpasswd`，改为只**检查**口令有没有来源
    （早一步报错，而不是等 cred 起不来）。
  - 变量 `WEB_HTPASSWD` 删除。
- `dev/svc.sh` 的开发态仍用 `mode = "ingress"`（vite 代理注入操作者头）——
  开发时不想每次输口令，且那条路本来只在 dev 存在。

### 升级注意

- **必须与组件一起发版**：`wist-cred` 需要带 `token` 模式的那一版（旧版会因不认识的
  `admin_password` 键**拒启**）；`wist-cred-web` 需要带登录框的那一版（旧版不会带
  `Authorization`，只会看到 401）。三个 tag 一起推。
- 口令先在 `.wist/sec-value.yml` 里放好（`cred_web_password`），否则 localize 当场失败。
- 升级后第一次打开页面会**先看到登录框**（口令 = `gops sec get --show cred_web_password`），
  不再有浏览器 basic auth 弹窗。

### Added

- **示例验证方** `dev/peer-example/`：一个**独立 crate**，依赖走已发布的 `wist-cred-peer`
  （不引本地 path），就是「一个服务怎么接入 cred」的样板。
  - `./dev/svc.sh start peer`：建系统 → 跑一次真实接入命令拿证书 → 起 mTLS 服务（:19455）；
  - `./dev/svc.sh peer-check`：签发 → 推送 → 本地验证 → 撤销 → 再验证，一条命令跑完；
  - `status` / `logs` / `stop` 都认 `peer`；它不随默认 `start` 启动（要先建系统、走接入）。
- **容器里的演示验证方（`COMPOSE_PROFILES=demo`）**：`CRED_DEMO_PEER` 非空时，localize 阶段用
  CA-S 给这个服务名签一张服务器证书并写种子（`identity/cred/onboarding/<name>/peer.json`），
  compose 的 `peer-demo` 服务直接拉起来 —— **不需要走一键接入**（那是给真机器用的）。
  默认关闭；开的时候两个变量一起写（`CRED_DEMO_PEER` + `COMPOSE_PROFILES`）。

### Changed

- **入口口令改为只存栈根密钥文件** `.wist/sec-value.yml` 的 `cred_web_password`
  （与 `wist-center-stack` / `wist-gateway-stack` 同一口径）：`scripts/init-cred.sh` 在 localize 时
  用 `gops sec get` 读它，只写 `configs/web/htpasswd` 的 apr1 摘要。
  - **行为变化**：不再“缺密钥就随机生成并打印一次”，改为 **fail-closed** —— 缺文件 / 缺键时
    localize 直接失败，并打印补密钥的命令。口令不再经过终端与 CI 日志。
  - 换口令 = 改密钥 + `gops sys localize`；同口令（同 salt）不重写 htpasswd（幂等，不无端重载入口）。
  - `.wist` 进 `sys-prj.yml` 的 `ignore` / `protect`：密钥不进交付包，升级也不碰。
- **入口 basic auth 提到 server 级**（`sys/configs/web/nginx.conf.tpl`）：以前只护 `/api/`，
  页面先加载出来、第一次 API 调用才弹认证框，用户取消后就是一片 401（看着像“没有登录入口”）。
  现在首屏 `/` 也验；`/onboarding/` 仍 `auth_basic off`（拿它的是机器，靠一次性券授权）。

## [0.1.1-alpha] - 2026-11-03

### 变更

- 默认镜像 tag 跟进到 `v0.1.1-alpha`（两个组件都发了这一版）。
- **镜像源是现场值，不是产品默认**：产品默认仍是 `ghcr.io/dayu-sec`；国内部署在
  `values/sys_value.yml` 里写 `CRED_REGISTRY: dy-sec.tencentcloudcr.com/cloud`，
  `gops sys localize` 即生效（与 gateway-stack 同一套口径）。镜像与 tag 由两个组件仓的
  release 流水线产出，本栈只负责编排。

## [0.1.0-alpha] - 2026-11-03

首个可部署栈：`wist-cred`（凭据服务）+ `wist-cred-web`（管理页面）一套编排，
带双向认证所需的 PKI 生成与验证方接入脚本。

### 新增

- **两个容器 + 一个宿主入口**：web 终止 TLS 并托管页面，`/api` 反代给 cred；
  cred 不发布任何宿主端口，只走专用网段（它的入站是明文 HTTP + 来源地址白名单）。
- **接入即用**：`scripts/gen-pki.sh` 生成两把 CA —— 一把签验证方的服务器证书，
  一把签 cred 自己的客户端证书（一把 CA 只干一件事）；验证方的私钥**从不生成在这里**。
- **验证方一键接入**：页面生成 `curl … | bash` 命令，对方机器上生成密钥、只交证书签名请求，
  证书运行期签出；`/onboarding/` 在入口上单独一条免认证 location，且不缓存。
- **可联通探测**：cred 用自己的客户端证书按周期探每个认证系统，页面显示在线/不通与延迟。
- `dev/svc.sh`：开发态一条命令起 cred + web（本地进程、不做 TLS），
  并提供 `token` / `verify` / `demo` / `onboard` 等自测入口；`verify`/`demo` 跑的是
  验证侧真实实现，不是模拟。
- 三个端到端自检脚本：接入（含券重放）、双向握手、心跳。

### 变更

- **认证系统改为运行期实体**：部署种子只负责首次导入，之后新增系统、改收数地址都在页面上做，
  不需要 `localize`、也不需要重启。
- 推送目标不再写进配置：一套共用身份 + 每个系统自己的地址，地址跟着注册表走。
- `dev/svc.sh demo` 的受众与角色改为从注册表读取，写死的名字在接入别的系统后会失效。

### 安全

- CA-I（签 cred 客户端证书）的**私钥不进容器**；容器只拿到公开证书当信任锚。
- 入口只由 nginx 写操作者身份头，客户端自带的同名头不会透传；cred 再用来源地址白名单二次确认。
- 站点私钥与 CRED 私钥只用只读挂载，逐个文件挂，不挂整个 identity 目录。
