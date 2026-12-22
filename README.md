# Macaroon · 安全令牌实战食谱

[![MoonBit](https://github.com/wccerty/macaroon/actions/workflows/ci.yml/badge.svg)](https://github.com/wccerty/macaroon/actions/workflows/ci.yml)

## 1 分钟签发与校验

把一张能操作报表的凭证交给同事前，先把权限缩到「只能读取第 7 号报表」。在仓库根目录运行第一个配方。

```sh
moon run cookbook/readonly_attenuation
```

```text
GET allowed
DELETE denied
```

签发端保留根密钥。持有令牌的人可以调用 `restrict` 增加条件，原令牌保持不变。服务端根据当前请求构造可信事实，逐条检查限制。

```moonbit
let root = @token.issue(key=b"demo only", identifier=b"report-7", location=b"reports")
let link = root.restrict(b"path = /reports/7").restrict(b"method = GET")
@verifier.verify(link, key=b"demo only", expected_identifier=b"report-7", exact=[b"path = /reports/7", b"method = GET"])
```

在自己的 MoonBit 模块中使用时，依赖名为 `wccerty/macaroon`，在 `moon.pkg` 中按需导入 `"wccerty/macaroon/token"`、`"wccerty/macaroon/verifier"` 和 `"wccerty/macaroon/codec"`。这里的 `expected_identifier` 来自服务端对目标报表的授权记录。同一密钥可以签发多张令牌，传入该参数可拒绝标识符不匹配的令牌。省略时由应用自行核对授权范围。上面的短密钥仅用于演示。完整错误处理见下方源码。

## 实战配方

| 场景与源码 | 在仓库根目录运行 | 预期输出，按行排列 |
| --- | --- | --- |
| [只分享一份报表](cookbook/readonly_attenuation/main.mbt) · 追加路径和方法条件 | `moon run cookbook/readonly_attenuation` | `GET allowed`<br>`DELETE denied` |
| [保险库要求二次认证](cookbook/third_party_auth/main.mbt) · 会话凭证与根签名绑定 | `moon run cookbook/third_party_auth` | `unbound denied`<br>`bound allowed` |
| [迁移历史凭证](cookbook/format_migration/main.mbt) · 保留非 UTF-8 标识符 | `moon run cookbook/format_migration` | `v1 -> v2 -> JSON verified` |

第二个配方里，签发方与认证方约定一次性挑战标识和独立密钥。认证方完成检查后使用 `issue` 签发 discharge。客户端用最终根令牌调用 `prepare_for_request`，将结果放到 `verify` 的 `discharges` 数组。嵌套凭证也分别绑定到同一个最终根签名。

## 三种序列化格式

| 格式 | 线上的值 | `@codec` 入口 | 写出规则 |
| --- | --- | --- | --- |
| v1 | `String` | `decode_v1` / `encode_v1` | 四位十六进制包长，外层无填充 Base64url |
| v2 binary | `Bytes` | `decode_v2` / `encode_v2` | 版本字节、varint 字段和单字节分隔符 |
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
moon check --deny-warn
moon test --target all
moon test --target all --release
moon build
moon test codec/reference_test.mbt -v
moon test verifier -v
```

从 [crypto](crypto/) 的 HMAC 和 secretbox 到 [token](token/) 的不可变令牌，再到 [codec](codec/) 和 [verifier](verifier/)，运行时仅依赖 MoonBit 核心库。测试直接内置参考数据，无需联网或安装上游库。CI 在调试和优化构建中分别运行四个后端。加密测试用一组独立生成的 libsodium 参考摘要核对 512 次连续封装，每次将封装结果纳入下一轮输入。

跨语言测试使用 [pymacaroons 0.13.0](https://pypi.org/project/pymacaroons/0.13.0/) 生成的[固定向量](codec/pymacaroons_test.mbt)，覆盖三种格式下的第一方与第三方条件、空条件、未绑定、正确绑定和错绑凭证。运行 `moon test codec/pymacaroons_test.mbt` 即可复现，无需安装 Python。

本项目按 [Apache-2.0](LICENSE) 发布，为纯 MoonBit 独立实现，未复制任何上游实现代码。协议和测试参考 [libmacaroons](https://github.com/rescrv/libmacaroons/tree/ca0211d8633c270b73e803cf7c2269f3b81cf530)（BSD-3-Clause）的格式文档、README 示例、`test/issue_48` 和 `test/unit`。在 [reference_test.mbt](codec/reference_test.mbt) 中可按原文件名核对 16 条验证向量（6 授权、10 拒绝）和 3 组序列化数据。参考数据的版权与许可见[线格式文档](docs/wire-formats.md#参考数据许可)。
