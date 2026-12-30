# Macaroon · 纯 MoonBit 可委托授权令牌库

[![MoonBit](https://github.com/wccerty/macaroon/actions/workflows/ci.yml/badge.svg)](https://github.com/wccerty/macaroon/actions/workflows/ci.yml)

用 Macaroons 签发可逐步缩小权限的凭证，验证第三方授权，并在 v1、v2 二进制和 v2 JSON 间迁移。运行时只依赖 MoonBit 核心库。

[API 与错误处理](docs/api.md) · [线格式对照](docs/wire-formats.md) · [性能基准](docs/benchmarks.md) · [依赖与参考来源](THIRD_PARTY.md) · [Mooncakes](https://mooncakes.io/docs/wccerty/macaroon)

## 0.5.0 多租户委托与共享额度

在[在线授权实验室](https://wccerty.github.io/macaroon/)试用授权收窄、额度耗尽和撤销，或在本地运行 `moon run delegation/example`。

- [delegation](delegation/README.md) 将租户、受众、方法、路径、时间和每批用量一起签入令牌。例如允许销售目录批量导出 100 行，整批只要有一项越界就拒绝。
- [state 接入示例](state/README.md#接入示例) 让原件和所有副本共享剩余次数与累计用量。服务端可直接用 `consume_wire` 验证整组凭证并扣减。状态限单进程串行使用，重启后丢失。

[版本记录与升级说明](CHANGELOG.md) · [选择授权接口](docs/api.md#多租户委托与共享额度)

## 0.4.0 限时分享

管理员把第 7 号报表分享给同事，链接从指定时间开始生效，五分钟后过期。服务端只允许报表服务上的 `GET /reports/7`。运行 [限时分享示例](cookbook/timed_share/main.mbt) 可看到生效前、开始时刻、服务不符和过期时刻的判定。

```sh
moon run cookbook/timed_share
```

新增的 [`policy` 包](docs/api.md#限时请求授权) 将服务、方法、路径和期限一起签入令牌。持有者还可以用 `restrict_all` 一次追加多条条件。与 pymacaroons 交换 v2 字符串时，使用 `encode_v2_base64` 和 `decode_v2_base64`。

## 安装与接入

安装 [MoonBit 工具链](https://www.moonbitlang.com/download/)，在自己的模块根目录添加依赖。下方接入示例也兼容 `0.1.0`。从 `0.2.0` 起，`encode_v1` 支持可选参数 `libmacaroons=true`。

```sh
moon add wccerty/macaroon@0.5.0
```

从 `0.3.0` 起，可使用 [`decode_request`](docs/api.md#整组凭证解码) 在解析前限制整组凭证的数量和字节数。在源码仓库运行 `moon run cookbook/third_party_auth` 可查看完整示例。

在目标包的 `moon.pkg` 中添加以下测试导入。业务代码使用时去掉 `for "test"`，需要序列化时再加入 `"wccerty/macaroon/codec"`。

```moonbit
import {
  "wccerty/macaroon/token",
  "wccerty/macaroon/verifier",
} for "test"
```

将以下内容放入同包的 `report_test.mbt`，运行 `moon test`。示例密钥仅供测试。

```moonbit
///|
test "read report 7" {
  let key = b"demo only"
  let root = @token.issue(key~, identifier=b"report-7", location=b"reports")
  let link = root.restrict(b"path = /reports/7").restrict(b"method = GET")
  @verifier.verify(link, key~, expected_identifier=b"report-7", exact=[
    b"path = /reports/7", b"method = GET",
  ])
}
```

签发端保留根密钥。持有者用 `restrict` 追加条件，原令牌保持不变。服务端从真实请求构造 `exact`，从授权记录取得 `expected_identifier`。多张令牌共用一个密钥时，该参数可阻止跨资源使用。省略时由应用自行核对授权范围。

## 在源码仓库运行示例

把一张能操作报表的凭证交给同事前，先把权限缩到「只能读取第 7 号报表」。在仓库根目录运行第一个配方。

```sh
moon run cookbook/readonly_attenuation
```

```text
GET allowed
DELETE denied
other report denied
```

## 实战配方

| 场景与源码 | 在仓库根目录运行 | 预期输出，按行排列 |
| --- | --- | --- |
| [只分享一份报表](cookbook/readonly_attenuation/main.mbt) · 追加路径和方法条件 | `moon run cookbook/readonly_attenuation` | `GET allowed`<br>`DELETE denied`<br>`other report denied` |
| [保险库要求二次认证](cookbook/third_party_auth/main.mbt) · 会话凭证与根签名绑定 | `moon run cookbook/third_party_auth` | `unbound denied`<br>`wrong root denied`<br>`other session denied`<br>`bound allowed` |
| [迁移历史凭证](cookbook/format_migration/main.mbt) · 保留非 UTF-8 标识符 | `moon run cookbook/format_migration` | `v1 -> v2 -> JSON verified`<br>`tampered record denied` |
| [限时分享报表](cookbook/timed_share/main.mbt) · 核对服务与时间边界 | `moon run cookbook/timed_share` | `before start denied`<br>`at start allowed`<br>`other service denied`<br>`at expiry denied` |
| [多租户批量导出](delegation/example/main.mbt) · 整批授权 | `moon run delegation/example` | `100 rows allowed`<br>`101 rows denied`<br>`mixed folders denied`<br>`other tenant denied`<br>`expired grant denied` |

第二个配方里，签发方与认证方约定一次性挑战标识和独立密钥。认证方完成检查后使用 `issue` 签发 discharge。客户端用最终根令牌调用 `prepare_for_request`，将结果放到 `verify` 的 `discharges` 数组。嵌套凭证也分别绑定到同一个最终根签名。

示例中的保险库通过 `decode_request` 同时读取 v2 二进制根令牌与 JSON 凭证。解析前先检查最多 1 份凭证、每条最多 4096 字节、合计最多 6144 字节。这些数值由应用指定。解码成功后仍须调用 `verify`。

## 三种序列化格式

| 格式 | 线上的值 | `@codec` 入口 | 写出规则 |
| --- | --- | --- | --- |
| v1 | `String` | `decode_v1` / `encode_v1` | 四位十六进制包长，外层无填充 Base64url |
| v2 binary | `Bytes` | `decode_v2` / `encode_v2` | 版本字节、varint 字段和单字节分隔符 |
| v2 binary 的文本封装 | `String` | `decode_v2_base64` / `encode_v2_base64` | 原始 v2 字节的无填充 Base64url，需要显式选择 |
| v2 JSON | `String` | `decode_json` / `encode_json` | 默认可读标识符，二进制值用 Base64url。可选 `mode=Hex` 或 `mode=Base64` |

混合格式的字节流可以用 `@codec.decode(data, max_bytes=4096)` 读取。这里的 4096 是示例应用为单条记录设置的字节上限。超限时在解码前返回 `InputTooLarge(actual, limit)`。用 `@codec.encode(m, V1)`、`@codec.encode(m, V2)` 或 `@codec.encode(m, V2Json)` 写出对应格式的字节。已知输入格式时可直接调用表中的专用函数。

v1 接受 `cid vid cl` 和 `cid cl vid` 两种顺序，写出统一采用前者。给 libmacaroons 的 C 读取器发送无位置的根令牌或凭证时，用 `@codec.encode_v1(m, libmacaroons=true)` 补入它要求的空位置包。

v2 JSON 默认要求根对象有 `v` 和 `c`。读取 pymacaroons 的省略写法时可显式调用 `@codec.decode_json(s, pymacaroons=true)` 或 `@codec.decode(data, pymacaroons=true)`。仅在字段缺失时补入版本 2 和空条件列表。已提供的版本仍须是数字 `2` 或字符串 `"2"`，`2.0`、`2e0` 和 `null` 均被拒绝。

三个解码器都返回 `@token.Macaroon`，可直接交给任一编码器。迁移保留字段、条件顺序和签名。v1 每包最多 65535 字节，超限显式报错。见[同一份令牌的字节和 JSON 对照](docs/wire-formats.md)，包括版本差异、十六进制字段名约定、填充与冲突处理。

## 密码链与安全边界

令 `H(k, x)` 为 HMAC-SHA256，`pair(k, a, b) = H(k, H(k, a) || H(k, b))`，`||` 表示字节拼接。

1. `K = H("macaroons-key-generator", key)`，初始签名为 `H(K, identifier)`。
2. 第一方条件将签名更新为 `H(previous, cid)`。验证器用 `exact` 做字节匹配，或交给 `general` 谓词。每条条件都要成立。未知条件应默认拒绝。
3. 第三方条件用前一签名作为 XSalsa20-Poly1305 的密钥，加密派生后的第三方密钥。`vid` 为 24 字节 nonce、16 字节标签和 32 字节密文。新签名为 `pair(previous, vid, cid)`。默认从宿主安全随机源取 nonce，失败时返回 `EntropyUnavailable`。显式传入 nonce 时必须保证同一密钥下不重复。
4. 绑定签名为 `pair(32 个零字节, root_signature, discharge_signature)`。验证器重新计算整条签名链，认证 VID，递归验证匹配凭证。每个第三方条件至少要有一份有效凭证。同一 CID 的候选都会检查，回调应无副作用。

**调用方负责的安全决策**

- 根密钥和第三方密钥应独立、高熵、保密。令牌和签名属于持有者凭证，避免记录到日志。
- 协议不签署令牌位置 `location` 和第三方位置 `cl`。默认验签无法发现这两处改动，切勿直接信任其中的地址。需要固定位置时，像[保险库示例](cookbook/third_party_auth/main.mbt)一样向 `@verifier.verify` 传入 `check_locations`，用可信配置核对根令牌和每份凭证的位置。位置不符时验证器以 `WrongLocation` 拒绝该候选。
- 只对已验证的令牌授权。应用应核对令牌标识符对应的资源和权限，根据真实请求构造条件事实，不能把令牌内的条件原样当作已满足事实。错误如 `BadSignature`、`WrongIdentifier`、`Unsatisfied(index)`、`MissingDischarge(index)`、`InvalidBox(index)` 和 `BadBinding` 用于内部诊断，对外统一拒绝。
- 绑定阻止把凭证挪到另一根签名。同一整套凭证仍可重复使用。一次性访问需要服务端追踪挑战状态，限时访问需要用可信时钟验证有效期。
- 验证器检测循环，单次最多检查 4096 个令牌实例（含根），嵌套上限为 64 层，超限拒绝。调用方应限制不可信输入的总大小。固定长度标签和签名比较遍历全部字节。实现未经独立安全审计，未验证各后端的恒定时间特性。
- 范围不包括 HTTP/gRPC 中间件、网络传输协议、密钥管理服务、外部数据库存储或自定义加密套件。

## 开发与复现

使用支持 `moon.mod` 的 MoonBit 工具链。全后端测试需要 Node.js 和原生 C 编译环境。

```sh
git clone https://github.com/wccerty/macaroon.git
cd macaroon
moon version --all
moon fmt --check
moon check --target all --deny-warn
moon info --target all
moon doc
moon build
moon test
moon test --target all
moon test --target all --release
moon coverage analyze -- -f full_summary
moon test codec/request_test.mbt -v
moon test codec/reference_test.mbt -v
moon test verifier -v
moon test policy -v
moon bench policy --target wasm --release --no-parallelize
```

从 [crypto](crypto/) 的 HMAC 和 secretbox 到 [token](token/) 的不可变令牌，再到 [codec](codec/) 和 [verifier](verifier/)，测试直接内置参考数据，无需联网或安装上游库。CI 运行四个后端的调试和优化测试，核对示例输出，再解压 `moon package --list` 生成的归档独立复测。加密测试用一组独立生成的 libsodium 参考摘要核对 512 次连续封装，每次将封装结果纳入下一轮输入。

跨语言测试使用 [pymacaroons 0.13.0](https://pypi.org/project/pymacaroons/0.13.0/) 生成的[固定向量](codec/pymacaroons_test.mbt)，覆盖三种格式下的第一方与第三方条件、空条件、未绑定、正确绑定和错绑凭证。运行 `moon test codec/pymacaroons_test.mbt` 即可复现，无需安装 Python。

### 双向互操作测试

在源码仓库中用 Python 3.11 和独立虚拟环境运行以下命令。首次安装依赖需要联网。Python 辅助程序只在源码仓库中使用，Mooncakes 包和普通 `moon test` 均无需 Python。

```sh
python -m venv _build/interop-env
# Linux / macOS
_build/interop-env/bin/python -m pip install --only-binary=:all: -r interop/requirements.txt
_build/interop-env/bin/python interop/check.py
```

Windows PowerShell 将命令中的 `_build/interop-env/bin/python` 换成 `./_build/interop-env/Scripts/python.exe`。脚本从仓库调用 `moon run interop`，仅使用演示密钥和临时凭证，不要在命令行传入真实令牌。两端分别签发、交换并验证 v1、v2 Base64url、v2 JSON 凭证。每种格式都会验证正确绑定、未绑定、错绑及过期四种结果，详见[线格式对照](docs/wire-formats.md#双向互操作范围)。

## 开源与来源

本项目按 [Apache-2.0](LICENSE) 发布，为纯 MoonBit 独立实现，未复制任何上游实现代码。协议和测试参考 [libmacaroons](https://github.com/rescrv/libmacaroons/tree/ca0211d8633c270b73e803cf7c2269f3b81cf530)（BSD-3-Clause）的格式文档、README 示例、`test/issue_48` 和 `test/unit`。在 [reference_test.mbt](codec/reference_test.mbt) 中可按原文件名核对 16 条验证向量（6 授权、10 拒绝）和 3 组序列化数据。参考数据的版权与许可见[线格式文档](docs/wire-formats.md#参考数据许可)。

开发使用 Codex 辅助实现、兼容性排查、测试和文档。维护者需复核生成内容，尤其是授权策略、跨语言向量和密码实现。
