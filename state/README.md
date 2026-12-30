# state · 跨请求授权状态

运行 `moon add wccerty/macaroon@0.5.0` 安装。本包使用 [delegation](../delegation/README.md) 的已签名范围与批量请求，增加跨请求共享的访问次数、累计用量、撤销、到期回收和有界事件历史。可以先[在线操作](https://wccerty.github.io/macaroon/)或查阅[调用代码](https://github.com/wccerty/macaroon/blob/main/playground/bridge.mbt)。

## 原生命令行

在 [GitHub 仓库](https://github.com/wccerty/macaroon)根目录运行 `python state/check_cli.py` 构建并自测，生成 `_build/bin/macaroon-grant`（Windows 为 `macaroon-grant.exe`）。这个配套工具使用多租户条件，与[独立 CLI](https://github.com/wccerty/macaroon/tree/main/applications/report_access)的精确目标策略分别验证。两者都能传递 v2 Base64url 文本。请为不同策略使用不同的签发密钥。命令行工具只在仓库中提供。

```bash
cli=./_build/bin/macaroon-grant
export MACAROON_KEY_HEX="$(python -c 'import secrets; print(secrets.token_hex(32))')"
export MACAROON_TOKEN="$("$cli" delegate export reports north GET,POST /reports 600 100)"
export MACAROON_TOKEN="$("$cli" attenuate GET /reports/7 300 40)"
"$cli" verify export reports north GET /reports/7 40
"$cli" verify export reports north GET /reports/7 41 || echo "exit $?"
```

delegate 签发目录权限，方法按 ASCII 升序排列，以逗号分隔。attenuate 无需密钥，把权限收窄到一个方法和精确路径，截止时间不会超出原件。两者 TTL 为 1 至 86,400 秒。verify 使用本机时钟和调用方提供的租户、请求、用量，离线返回 ALLOW（0）或 DENY（1）。参数或配置错误返回 2。独立进程之间不共享内存，检查撤销与累计额度需要长驻服务中的 Store。

## 接入示例

添加依赖后，在自己项目的 `moon.pkg` 中添加以下测试导入。用于业务代码时去掉 `for "test"`。

```moonbit
import {
  "wccerty/macaroon/state",
  "wccerty/macaroon/delegation",
  "wccerty/macaroon/codec",
} for "test"
```

将下例保存到同包的 `quota_test.mbt` 并运行 `moon test`。固定密钥、前缀和时间只用于测试。部署时使用专用的 32 字节随机密钥和每次启动独立生成的 16 字节随机前缀。

```moonbit
///|
test "shared export quota" {
  let key = Bytes::make(32, 1)
  let prefix = Bytes::make(16, 2)
  let store = @state.Store::new(key~, prefix~)
  let scope : @delegation.Scope = {
    audience: "reports", tenant: "north", methods: ["GET", "POST"],
    resource: Subtree("/reports"), not_before: 100L,
    expires_at: 700L, max_units: 120L,
  }
  let root = store.issue(scope~, now=100L, requests=3, units=120L)
  let copy = @delegation.attenuate(root, scope={
    ..scope, methods: ["GET"], resource: Subtree("/reports/sales"),
    expires_at: 400L, max_units: 60L,
  })
  assert_true(scope.valid())
  let wire = @codec.encode(copy, V2)
  let receipt = store.consume_wire(wire, expected_identifier=root.identifier,
    request={
      audience: "reports", tenant: "north", now: 101L,
      operations: [{verb: "GET", path: "/reports/sales/day", units: 40L}],
    })
  assert_eq(receipt.remaining_requests, 2)
  assert_eq(receipt.remaining_units, 80L)
  assert_true(store.revoke(root.identifier, now=102L))
  assert_true(store.balance(root.identifier).status(now=102L) is Revoked)
}
```

## 状态与调用约定

| 接口 | 语义 |
| --- | --- |
| `Store::new` | 每个实例使用自己的前缀与顺序号生成公开 ID。capacity 默认 1,024，范围 1–100,000。history_limit 默认 128，范围 0–10,000。 |
| `issue` | 签发前校验预算、时间与范围。容量满时先清理过期记录，仍满则返回 Capacity。 |
| `consume` | 验证预期 ID、整批操作和可选绑定凭证。核准后扣一次访问和整批用量，返回新余额。拒绝不扣减。 |
| `consume_wire` | 接受 v1、原始二进制 v2 或 v2 JSON 字节串。整组限额检查及解码通过后执行与 consume 相同的验证和扣减。默认最多 16 份凭证、每条 16 KiB、合计 64 KiB，解码失败返回 Decode。 |
| `balance` / `Balance::status` | 返回不可变快照及根授权状态。副本可以更早到期，必须用 consume 逐次授权。 |
| `revoke` | 由可信管理端调用，撤销同一根下的所有副本。首次返回 true，重复撤销返回 false。 |
| `collect` / `size` | 到期点即回收，返回删除数量。到期前已撤销或已用尽的记录仍占用容量。 |
| `history` | 按从旧到新返回最近的签发、使用、撤销和已登记授权的拒绝事件。队列满时覆盖最早记录，0 表示禁用。事件包含 ID、时间和实际扣减量，不含令牌、密钥、租户和路径。 |

所有修改状态的操作都需要服务端可信 Unix 秒。时钟不得回退，包括拒绝请求所用的时间。请求 ID 从服务端授权上下文取得，单次批量上限来自签名，累计预算由服务端维护。字节输入应先用 [decode_request](../codec/request.mbt) 限制解码量，独立实施管理员身份检查。

此实现面向单进程串行调用。重启时状态丢失，不可重用同一密钥和前缀组合。消费成功后即扣减，外部工作失败不会自动回滚。多实例或持久化服务需用共享事务存储实现等价检查与扣减。历史记录是内存诊断信息，不能替代持久审计。不要把浏览器演示当成服务端。

```sh
moon test state --target all
moon test state --target all --release
```

[测试](store_test.mbt)覆盖拒绝时整体不扣费、余量用尽、过期复用容量、撤销副本、时钟回退、容量上限和事件环形队列。
