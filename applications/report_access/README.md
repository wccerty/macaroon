# 限时报表分享与独立授权 CLI

这个独立 MoonBit 模块从 [Mooncakes](https://mooncakes.io/docs/wccerty/macaroon) 安装 `wccerty/macaroon@0.4.0`，只使用公开 API。可将本目录单独复制到仓库外执行。它不随库发布。

财务人员可以按报表签发限时、限次的读取凭证，再查询用量或提前撤销。接收者可以给自己的副本增加更早的截止时间。接收者只能看到发票张数和金额合计，无法获取明细或管理员凭证。

## 快速复现

从仓库根目录执行。需要 MoonBit（moonc ≥ 1.0.0-rc3）、可用的 Native C 工具链、Python 3.11 和 Node.js 20 或更新版本。首次解析依赖需要网络。Python 和 Node 只用标准库，无需 pip 或 npm 安装。

```sh
cd applications/report_access
moon update
moon tree
python build.py
python demo.py
```

若系统仅提供 `python3`，将下文的 `python` 换为 `python3`。确认依赖树列出 `wccerty/macaroon@0.4.0`。构建脚本根据 Moon 的产物清单复制原生可执行文件和 JS 模块到 `_build/bin/`。演示临时生成两份独立密钥，启动随机回环端口，使用 [sales.json](sales.json)，结束时关闭服务。预期输出如下。

```text
Created share with 2 reads
Recipient read {'report': '7', 'invoices': 2, 'total_cents': 17300, 'remaining': 1}
Owner sees 1 read left
After revocation: HTTP 403
```

## 离线验证 CLI

构建后可单独运行 `_build/bin/macaroon`（Windows 为 `macaroon.exe`），无需服务进程。以下命令只使用一次性演示密钥。请在独立终端运行，完成后关闭该终端。避免启用命令跟踪或记录令牌输出。

**Bash**

```bash
cli=./_build/bin/macaroon
export MACAROON_KEY_HEX="$(python -c 'import secrets; print(secrets.token_hex(32))')"
export MACAROON_TOKEN="$("$cli" issue invoice reports GET /reports/7 300)"
export MACAROON_TOKEN="$("$cli" shorten 60)"
"$cli" verify invoice reports GET /reports/7
"$cli" verify invoice reports GET /reports/8 || echo "exit $?"
```

**PowerShell**

```powershell
$cli = '.\_build\bin\macaroon.exe'
$env:MACAROON_KEY_HEX = python -c "import secrets; print(secrets.token_hex(32))"
$env:MACAROON_TOKEN = & $cli issue invoice reports GET /reports/7 300
$env:MACAROON_TOKEN = & $cli shorten 60
& $cli verify invoice reports GET /reports/7
& $cli verify invoice reports GET /reports/8
$LASTEXITCODE
```

预期依次得到 `ALLOW`、`DENY` 和退出码 1。命令帮助为 `--help`。

| 命令 | 环境变量 | 成功结果 |
| --- | --- | --- |
| `issue ID AUDIENCE METHOD PATH TTL` | `MACAROON_KEY_HEX`（64 位十六进制） | v2 Base64url 令牌 |
| `shorten TTL` | `MACAROON_TOKEN` | 增加截止条件的副本，原件不变 |
| `verify ID AUDIENCE METHOD PATH` | 上述两个变量 | `ALLOW` |

成功返回 0，凭证解码或授权失败返回 1 并输出 `DENY`，命令或配置错误返回 2 并显示用法。调用方仅在 verify 返回 0 且输出 ALLOW 时放行。ID、受众、方法与路径由验证方提供，来自可信业务上下文。TTL 为 1 至 3600 的十进制秒数，禁止前导零。时间取本机 Unix 秒，生效时刻包含在内，截止时刻排除在外。令牌上限 4096 个字符。

`shorten` 不需要签名密钥，也不验证来源。所有时间条件同时生效，后加的条件无法延长原有效期。离线 verify 不查询撤销和配额。服务签发的凭证可用其分享 ID、`reports GET /reports/7` 和签发密钥离线检查。独立签发的凭证没有对应的服务端记录，无法直接读取报表。

### 管道与批量验证

CLI 延续 0.4.0 的精确目标策略。使用 `--stdin` 从标准输入读取令牌，此时忽略 `MACAROON_TOKEN`。命令行参数不接收密钥和令牌。单条文本上限 65,536 个 UTF-16 代码单元，标准输入总上限 524,544 字节。原有 verify 和 shorten 仍使用 4,096 字符上限。

| 命令 | 说明 |
| --- | --- |
| `version` 或 `--version` | 显示依赖的库版本 |
| `inspect [格式]` | JSON 摘要含标识符十六进制、条件数、第三方条件数和位置有无。标记 verified=false，不显示签名或条件正文。 |
| `check [格式]` | 只检查解码是否成功，返回 VALID_FORMAT_ONLY。此结果不能用于放行。 |
| `convert 源格式 目标格式` | 转换后解码并核对令牌结构，无法无损往返时返回错误。 |
| `batch-verify ID AUDIENCE METHOD PATH --stdin` | 每行一枚 v2 令牌，共用同一组可信目标和时钟，依序返回逐行 JSON 判定及汇总。允许 1 至 128 行，空行或超限返回 2。 |

格式可用 `v1`、`v2`（默认，Base64url）、`json`（v2 JSON）。`--json` 将普通结果封装为 ok 和 result 字段，输入错误含 error 字段。inspect 和 batch-verify 始终直接输出 JSON。凭证拒绝返回 1，批量中任意一条被拒绝也返回 1。转换、查看和检查均不需要签名密钥。授权时请调用 verify。转换产物仍是凭证，请勿记录输出。

沿用上文 Bash 会话中的 cli 和密钥，在仓库应用目录运行以下示例。

```bash
"$cli" issue invoice reports GET /reports/7 300 | "$cli" inspect --stdin
"$cli" issue invoice reports GET /reports/7 300 | "$cli" convert v2 json --stdin | "$cli" convert json v2 --stdin | "$cli" verify invoice reports GET /reports/7 --stdin --json
{ "$cli" issue invoice reports GET /reports/7 300; "$cli" issue invoice reports GET /reports/8 300; } | "$cli" batch-verify invoice reports GET /reports/7 --stdin
```

最后一条命令预期一条允许、一条拒绝，退出码 1。此应用保留对 0.4.0 的兼容性验证。需要多租户授权或通用额度管理时，请参阅 [0.5.0 状态包接入示例](https://github.com/wccerty/macaroon/tree/main/state#接入示例)。

## 作为 HTTP 服务运行

在本目录为服务进程配置两份独立的随机 32 字节十六进制值。签名密钥只保留在受信任的签发与验证端。管理员客户端只需 `REPORT_ADMIN_HEX`，接收者只需返回的 token。以下示例用 Bash 启动服务，PowerShell 可沿用上面的密钥生成命令并分别赋值。

```bash
export MACAROON_KEY_HEX="$(python -c 'import secrets; print(secrets.token_hex(32))')"
export REPORT_ADMIN_HEX="$(python -c 'import secrets; print(secrets.token_hex(32))')"
node server.mjs
```

默认监听 `127.0.0.1:8080`，可用 `PORT=0` 自动选端口。所有请求均无正文，使用一个 `Authorization: Bearer <凭证>` 头。可参考 [demo.py](demo.py) 中的 `demonstrate` 编写客户端。

| 请求 | 身份 | 响应 |
| --- | --- | --- |
| POST /reports/7/shares | 管理员 | 201，返回 id、token、expires_at（Unix 秒字符串）、max_reads |
| GET /reports/7 | 接收者 | 200，报表编号、发票数、合计分数和扣减后的 remaining |
| GET /reports/7/shares/{id} | 管理员 | 200，剩余次数和截止时间，查询不扣次数 |
| DELETE /reports/7/shares/{id} | 管理员 | 200，撤销原件及所有副本 |

POST 可设 `X-TTL-Seconds`（1–3600，默认 300）和 `X-Max-Reads`（1–100，默认 1）。服务端生成随机 128 位分享 ID。只有成功授权的读取会扣减，副本共用配额。出错时检查 HTTP 状态码和 JSON 的 error 字段。

- 400 表示参数、重复请求头或正文错误，401 表示读取时缺少凭证，403 表示禁止访问，包括过期、撤销、配额耗尽或授权范围不符。
- 404 表示没有对应报表、路由或有效管理记录，405 表示该路由不支持此方法。请求必须使用原始规范路径，不加查询参数。
- 最多保留 1024 条分享记录，签发时回收过期记录。容量已满或活跃 ID 冲突返回 503。

可将 `REPORT_DATA` 指向 UTF-8 JSON 文件。最多 1 MiB，包含 1 至 10000 行发票的数组。每项有三个字符串字段，report 为 1–999999，invoice 全局唯一且长度 1–64，cents 为 1–100000。数字字段用无前导零的十进制字符串，逐行校验并以整数分汇总。重复发票、重复 JSON 键或非法金额会阻止启动。

**部署边界**　[MoonBit 业务层](access/service.mbt) 同步处理检查和扣减，[Node 适配层](server.mjs) 负责 HTTP、时钟、随机数和管理员认证。示例仅供单进程本机使用，重启清空授权记录，已有令牌随之失效。次数在生成成功响应时扣减，网络中断不会退回。实际多实例部署需要共享事务存储、可靠时钟、TLS、密钥管理与管理员身份系统。不要将此演示服务直接暴露在公网。

## 测试

```sh
moon fmt --check
moon check --target all --deny-warn
moon test access --target all
moon test access --target all --release
python build.py
python integration.py
python demo.py
```

四个后端在 Debug 和 Release 下各运行 11 项 MoonBit 测试。[基础测试](access/access_test.mbt)覆盖生效和过期边界、撤销、ID 冲突、输入限制等。[容量和金额测试](access/limits_test.mbt)使用固定时钟和内存中生成的数据，可单独运行 `moon test access/limits_test.mbt --target all --verbose`。

| 边界 | 预期结果 |
| --- | --- |
| 1,024 条活跃授权 | 新签发返回 503。用完最后一次读取后可补发一条，再次签发仍返回 503。 |
| 只有一条记录到期 | 到期前一秒仍满额，到期时恰好回收一个名额。旧凭证读取返回 403，其他有效授权仍可用。 |
| 10,000 张发票 | 每张 100,000 分时，汇总值恰为 1,000,000,000 分。第 10,001 张使整份数据被拒绝，即使文件仍小于 1 MiB。 |

原生 CLI 与 JS 适配层分别构建。[10 项黑盒测试](integration.py)通过子进程和本机 HTTP 请求核对格式往返、标准输入、批量验证、错误路径、CLI 与服务互用、另一份发票数据及并发配额。六个请求争用同一次授权时应只出现一个 200 和五个 403。演示另行运行，不重复计入测试数。
