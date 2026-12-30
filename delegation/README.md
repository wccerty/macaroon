# delegation · 多租户批量授权

运行 `moon add wccerty/macaroon@0.5.0` 安装。此包复用 `token`、`codec`、`verifier`。单个精确目标仍可使用 [policy](../policy/policy.mbt)。两个包使用不同的条件语法，不能直接混用。跨请求限额与撤销见 [state](../state/README.md)。

## 运行示例

在仓库根目录使用 moonc 1.0.0-rc3 或更新版本运行以下命令。全后端测试还需要 Node.js 与本机 C 编译环境。

```sh
moon run delegation/example
moon test delegation --target all
moon test delegation --target all --release
```

[完整示例](example/main.mbt)模拟报表导出。签发者允许北区仓库使用 GET 或 POST 访问报表目录，每批最多 1,000 行。持有人把权限收窄至销售目录下的 GET，缩短有效期，并将每批上限改为 100 行。

| 输入 | 结果 |
| --- | --- |
| 40 行日报与 60 行周报 | 100 rows allowed |
| 周报改成 61 行 | 101 rows denied |
| 将周报换成同名前缀的相邻目录 | mixed folders denied |
| 租户变为 south | other tenant denied |
| 到达收窄后的截止秒 | expired grant denied |

## 接入

在调用包的 `moon.pkg` 中添加以下导入，详见 [示例](example/moon.pkg)。

```moonbit
import {
  "wccerty/macaroon/delegation",
  "wccerty/macaroon/codec",
}
```

| 接口 | 用法 |
| --- | --- |
| `Scope::valid` / `Request::valid` | 检查范围或请求的字段是否合法。不会验签、判断当前授权或扣减额度。 |
| `issue` | 用签发密钥、非空 ID 和完整 Scope 签发，调用者只得到带限制的令牌。 |
| `Scope::intersect` | 计算两个范围的交集。租户、受众必须相同，方法取交集，资源取更具体的范围，时间取重叠区间，用量取较小值。 |
| `inspect_unverified` | 汇总根令牌的一方条件，供展示或规划委托。没有验证签名，也不包括第三方凭证。 |
| `attenuate` | 无需密钥。只允许保留原范围或进一步收窄，范围相同时不重复追加。原件仍有效。 |
| `authorize` | 对已解码的令牌校验签名、可信 ID、第三方凭证及整批请求。仅成功返回才允许执行业务。 |
| `authorize_wire` | 对 v1、原始二进制 v2、v2 JSON 的字节串先做整组限额检查，再解码并授权。默认最多 16 份第三方凭证，每条 16 KiB，整组 64 KiB。 |

### 授权条件

每次委托增加一条完整的第一方条件。下例为签名覆盖的 UTF-8 字节内容，字段间恰有一个 ASCII 空格。

```text
grant-v1 warehouse north GET,POST tree /reports 100 400 1000
```

`grant-v1` 是本包的应用语法标识，与 Macaroons 外层序列化版本无关。每条最多 1,024 字节，未知语法和不规范的字段直接拒绝。

- 受众和租户各 1 至 64 个 ASCII 字符，仅允许字母、数字、点、短横线、下划线和波浪号。比较区分大小写。
- 方法集合包含 1 至 16 个不重复的大写字母串，每个长度 1 至 16，按 ASCII 字典序严格递增，用逗号分隔。
- `exact` 仅匹配指定路径。`tree` 包含自身及下级路径。`/reports` 不匹配 `/reports-old`。以斜杠开头，最长 512 个 ASCII 字符。段内允许的字符与租户一致。禁止空段、点段、百分号转义和查询参数。根路径 `/` 单独允许。
- 起始时间、截止时间、用量上限为无前导零的非负十进制 Int64。起始时间包含，截止时间排除，起始时间必须更早。用量上限必须为正。
- 每批 1 至 128 个操作。每项都有方法、路径和正整数用量，重复操作重复计入。按剩余额度逐项扣减以避免整数求和溢出。

### 服务端注意事项

从可信服务上下文获取租户、受众、时钟、预期 ID、路由和用量。使用独立的签发密钥与 ID 命名空间。服务端必须自行计算和落实用量，例如让实际查询遵守已核准的行数限制。单批验证不会跨请求累计，也不会阻止凭证重放。撤销、全局配额和事务控制由服务端承担。

若使用第三方凭证，应先完成全部收窄，再将每份凭证绑定到最终根签名。第三方附加的一方条件也须符合本包语法。根令牌本身必须有完整授权条件。位置检查默认不启用，需要时通过 `check_locations` 显式配置。

本地排查可区分输入错误、范围无交集（`Disjoint`）、扩大权限（`WouldWiden`）、无根范围（`MissingScope`）、解码错误（`Decode`）及验证失败（`Denied`）。对外只返回必要的拒绝结果。预览或收窄成功均不能替代服务端验证。

[范围与批量测试](delegation_test.mbt) · [传输、绑定与异常输入测试](transport_test.mbt)
