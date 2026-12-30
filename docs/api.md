# Macaroon API 使用指南

[安装与最小测试](../README.md) · [三种线格式](wire-formats.md) · [许可证和来源](../THIRD_PARTY.md)

在模块根目录运行 `moon info --target all` 可生成各包的 `pkg.generated.mbti`。用 `moon doc --serve` 浏览完整签名与可执行文档示例。业务层通常只需导入 `token`、`verifier` 和 `codec`。

## 多租户委托与共享额度

0.5.0 在保留原有接口的基础上新增两个包。精确的单目标链接仍可使用 `policy`。不同条件语法应使用独立密钥，已有令牌继续按原策略验证。

| 场景 | 接口与约束 |
| --- | --- |
| 签发与收窄 | [delegation](../delegation/README.md) 的 `issue` 签发完整范围，`attenuate` 取更窄范围。时间采用左闭右开的 Unix 秒区间。 |
| 无状态验证 | `authorize` 接收已解码对象，`authorize_wire` 接收字节。两者检查整批操作，成功只对当次请求有效。`valid()` 和 `inspect_unverified` 仅供输入检查和展示。 |
| 跨请求额度 | [state 完整示例](../state/README.md#接入示例) 用 `Store::issue` 登记授权，再调用 `consume` 或 `consume_wire`。只有成功才扣一次请求和整批用量。原件和副本共享同一记录。 |
| 诊断 | `StateError::Decode` 表示输入解码失败，`Rejected` 包含授权错误，`InsufficientUnits` 表示累计余额不足。`Inactive` 区分撤销、到期与耗尽。回收后返回 `UnknownGrant`。对外统一拒绝。 |

`consume_wire` 的 `max_discharges`、`max_record_bytes` 和 `max_total_bytes` 均为含上限的非负数。根令牌计入总字节数。文本封装的 v2 Base64url 需先限制输入长度，再通过 `decode_v2_base64` 与 `consume` 使用。请求时间、预期 ID 和实际操作由服务端提供。已登记授权的解码失败也会推进时钟并记录拒绝。回退的时间会触发 `ClockRegression`。

## 签发和委托

| 接口 | 语义 |
| --- | --- |
| `@token.issue(key~, identifier~, location?)` | 以原始密钥和标识符签发无条件令牌。签发第三方凭证时传入该挑战的独立密钥和 CID。不要预先调用 `derive_key`。 |
| `m.restrict(condition)` | 追加必须满足的第一方条件，返回新令牌。按原始字节比较，不自动解析时间、路径或 Unicode。 |
| `m.restrict_all(conditions)` | 按输入顺序批量追加第一方条件，保留重复项与二进制值。接受 `ArrayView[Bytes]`，空输入返回原令牌。签名与逐条追加一致，仅复制一次已有条件。 |
| `m.third_party(key~, identifier~, location?, nonce?)` | 追加第三方条件。调用方负责安全交付挑战和密钥。默认向宿主请求随机数。同一封装密钥下禁止重用 nonce。 |
| `root.prepare_for_request(discharge)` | 用最终根签名绑定一份第三方凭证。每一层都绑定到同一个根。根令牌继续追加条件后，应从未绑定凭证重新绑定。 |

`Macaroon` 包含 `identifier`、可选的 `location`、只读的 `caveats` 和 `signature`。每个 `Caveat` 包含 `identifier`、可选的 `location` 和 `vid`。只有 `vid=None` 才是第一方条件。即使是空 VID，也必须走第三方认证。公开结构允许调用方构造数据，字段值须经验证才能授权。

`third_party` 抛出 `@token.SealError` 时，`EntropyUnavailable` 表示宿主无法提供随机数，`InvalidNonceLength` 或 `InvalidSignatureLength` 分别表示长度不等于 24 或 32 字节。熵源不可用时应停止签发，禁止回退到固定值。

## 限时请求授权

`0.4.0` 新增 `wccerty/macaroon/policy`，适合按服务、请求方法、路由和有效期限制的分享链接。将 `token`、`policy` 和 `codec` 三个包导入测试包后，可运行以下例子。

```moonbit
///|
test "timed report" {
  let key = b"demo only"
  let target : @policy.Target = {
    audience: b"reports",
    verb: b"GET",
    path: b"/reports/7",
  }
  let grant = @token.issue(key~, identifier=b"report-7")
  let link = @policy.restrict(grant, target~, not_before=100L, expires_at=400L)
  let wire = @codec.encode_v2_base64(link)
  let received = @codec.decode_v2_base64(wire, max_chars=4096)
  @policy.authorize(received, key~, target~, expected_identifier=b"report-7", now=100L)
}
```

示例固定时钟便于复跑。实际服务必须从可信配置和路由结果重新构造目标，独立传入授权记录中的 `expected_identifier` 及服务端当前 Unix 秒数。签发端只交付已限制的令牌。持有者也能添加条件，不能仅凭某条条件出现就判断它由签发端添加。应用应使用独立密钥或可信授权记录隔离不同用途。

| 参数 | 写入的第一方条件 | 检查规则 |
| --- | --- | --- |
| `target.audience` | `audience = reports` | 非空服务标识，限 ASCII 字母、数字和 `-._~`。区分大小写。 |
| `target.verb` | `method = GET` | 一个或多个大写 ASCII 字母，逐字节匹配。 |
| `target.path` | `path = /reports/7` | 接受 `/` 或以斜杠分隔的非空路径段。段字符同服务标识，排除 `.` 与 `..` 两种完整段。拒绝查询串、百分号转义和尾部空段。 |
| `not_before` | `time >= 100` | 可选，包含起始时刻。 |
| `expires_at` | `time < 400` | 必填，截止时刻已失效。 |

这套条件语法是本库约定。时间值使用非负 `Int64` 十进制整秒，除单个 `0` 外无前导零，不接受符号、指数或小数。有效期须非空。路径使用服务端规范路由，不做 URL 解码或重写。需要按查询参数区分授权时，应另行核对。

`authorize` 先调用原有验证器，接受 `discharges` 和 `check_locations`。所有条件都必须成立，未知条件默认拒绝。根令牌自身必须具有服务、方法、路径、过期时间四种第一方条件，不能由第三方 CID 或凭证补足。重复的时间条件取交集。另有自定义条件语法的应用可继续直接使用 `@verifier.verify`。

`PolicyError` 的 `InvalidTarget` 和 `InvalidTime` 表示调用方传入的目标或时间无效。`IncompleteScope` 表示通过验签的根令牌缺少必要条件。`Rejected(reason)` 保留原 `Denied` 原因，包括过期或错误时间格式对应的 `Unsatisfied(i)`。生产环境应统一拒绝并避免向外暴露细节。见[限时分享示例](../cookbook/timed_share/main.mbt)。

## 根据实际请求验证

`@verifier.verify(root, key~, expected_identifier?, check_locations?, exact?, general?, discharges?)` 成功时返回 `Unit`。验证失败抛出 `@verifier.Denied`，业务端应拒绝请求。

1. 使用服务端保存的原始密钥。用 `expected_identifier` 固定目标资源。省略此项时，签名正确的同密钥令牌仍可能属于其他资源。
2. `check_locations` 默认为允许。只有根或候选凭证自身验签成功才会调用位置检查。位置未经签名，不可直接用于网络访问。
3. 用当前请求的可信事实填充 `exact`。未精确命中才调用 `general`，默认拒绝。每条第一方条件都必须成立。空条件列表不隐含任何资源或方法限制。
4. `discharges` 是已绑定凭证的平铺数组。每个第三方条件至少要有一份有效凭证。同一 CID 的候选逐个检查，前一个成功也不会跳过其余候选。回调应无副作用，完整验证返回后才执行业务操作。

| 拒绝原因 | 排查方式 |
| --- | --- |
| `BadSignature`、`BadBinding` | 分别检查根密钥与签名链、凭证密钥与最终根绑定，包括签名长度。 |
| `WrongIdentifier`、`WrongLocation` | 检查服务端资源记录、可信路由配置和位置回调。 |
| `Unsatisfied(i)` | 失败令牌的第 i 条第一方条件未满足。索引从 0 开始，嵌套时以子令牌为准。 |
| `InvalidBox(i)`、`MissingDischarge(i)` | 第 i 条 VID 长度或认证错误，或没有匹配 CID 的凭证。 |
| `Cycle`、`WorkLimit` | 检查循环引用或工作量。最多 64 层凭证、4096 次令牌检查，含根与失败的候选。超过预算会拒绝整个请求。 |

完整流程见[保险库示例](../cookbook/third_party_auth/main.mbt)。绑定不提供单次消费保证，业务端应自行处理过期和重放。

## 整组凭证解码

`0.3.0` 新增 `@codec.decode_request`。当请求包含一张根令牌和多份第三方凭证时，先检查全部输入的数量与长度，再解析任何一条记录。不同记录可以使用不同线格式。以下代码片段假定服务端已取得 `root_wire`、`proof_wires`、`key` 和可信的 `session`。

```moonbit
let (root, discharges) = @codec.decode_request(
  root_wire,
  discharges=proof_wires,
  max_discharges=4,
  max_total_bytes=8192,
  max_record_bytes=4096,
)
@verifier.verify(root, key~, expected_identifier=b"vault-7",
  exact=[b"session = " + session], discharges~)
```

- `max_discharges` 和 `max_total_bytes` 必填。根令牌只计入字节总数。重复、无关和嵌套凭证逐条计数，返回的凭证顺序与输入一致。
- `max_record_bytes` 可选，作用于每一条记录，包括根令牌。按传入的原始字节计量，含 v1 外层 Base64 和 JSON 空白。所有上限均允许恰好相等。
- `pymacaroons=true` 对每条 JSON 生效。默认严格检查版本和条件数组。任一条失败都会中止整组解码。

| `@codec.RequestError` | 处理建议 |
| --- | --- |
| `InvalidLimits` | 检查配置，所有上限必须非负。 |
| `TooManyDischarges(actual, limit)` | 凭证条数超过上限，尚未扫描各条长度。 |
| `RequestTooLarge(limit)` | 根令牌与凭证合计超过上限。 |
| `InvalidRoot(error)` | 检查根令牌的 `WireError`，单条超限为 `InputTooLarge(actual, limit)`。 |
| `InvalidDischarge(i, error)` | 第 i 份凭证有误，索引从 0 开始。保留原始 `WireError`。 |

该接口接收已读入内存的字节数组。传输层仍需限制请求体大小。解码成功只表示格式有效，授权依赖后续验签与业务条件检查。完整流程见[保险库示例](../cookbook/third_party_auth/main.mbt)。

## 存储和传输

需要将 v2 二进制令牌作为 ASCII 字符串传输时，使用 `@codec.encode_v2_base64(m)` 和 `@codec.decode_v2_base64(wire, max_chars=4096)`。限额按输入字符计，包括填充。超限返回 `InputTooLarge`。未传 `max_chars` 时不限制长度。调用方应预先限制传输大小，成功读取后仍需验签。

`@codec.encode(m, V1 | V2 | V2Json)` 写出一条 `Bytes` 记录。读取时优先使用 `@codec.decode(data, max_bytes=4096)`，按应用调整单条记录上限。默认不限制大小。另需限制整个请求的大小和凭证数量，验证工作量上限不包含解析和建立索引的成本。

已知格式时可直接调用 `encode_v1/decode_v1`、`encode_v2/decode_v2` 或 `encode_json/decode_json`，专用解码入口不带字节预算。v1 和 JSON 使用 `String`，v2 使用裸 `Bytes`。v1 写出时可用 `libmacaroons=true` 补空位置。JSON 支持 `Compact`、`Base64` 和 `Hex`，稀疏 JSON 须显式开启 `pymacaroons=true`。完整例子见[迁移示例](../cookbook/format_migration/main.mbt)。

| `@codec.WireError` | 含义 |
| --- | --- |
| `InputTooLarge(actual, limit)` | 原始记录字节数超过预算，尚未解析。 |
| `Truncated(at)`、`BadLength(at)`、`BadTag(at)` | 截断、包长或类型错误。偏移从 0 开始，v1 使用剥掉 Base64 外层后的偏移。 |
| `BadSignatureLength` | 签名必须为 32 字节。长度正确仍需验签。 |
| `BadBase64`、`BadHex`、`BadText` | 检查字母表、填充、十六进制字符和 UTF-8 编码。 |
| `BadJson`、`BadField(name)`、`Conflict(name)` | JSON 结构、重复键、字段类型、缺失字段、未知成员或同字段多种表示。 |

## 底层接口

`@crypto.hmac`、`derive_key` 和 `hash2` 返回 32 字节摘要。`equal` 对等长输入遍历全部字节。`seal` 接收 32 字节前序签名、24 字节 nonce 和 32 字节派生密钥，返回可选的 72 字节 VID。`unseal` 认证成功才返回派生密钥，长度或认证错误返回 `None`。`Caveat::update` 与 `@token.bind` 仅计算签名，不执行授权。协议公式和审计边界见 [README](../README.md#密码链与安全边界)。
