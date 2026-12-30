# 版本记录

## 0.5.0

- 新增 [delegation](delegation/README.md)。按租户、受众、方法、路径、时间及单批用量签发和收窄授权。可通过 `Scope::valid` 和 `Request::valid` 提前检查输入。
- 新增 [state](state/README.md)。在单进程串行调用下管理原件和副本共享的次数、累计用量、撤销、过期回收及有界事件历史。`Store::consume_wire` 将整组解码限额、验证和扣减合并为一次调用。
- 保留 0.4.0 的五个包及其公开接口。现有 `policy` 令牌继续使用原验证入口。采用多租户条件时请用独立密钥重新签发，保留各自的验证路径。
- CLI、报表服务和浏览器演示可从 [GitHub](https://github.com/wccerty/macaroon) 获取。运行库无需额外的 Mooncakes 依赖。

## 0.4.0

- 新增 [policy](docs/api.md#限时请求授权)、批量追加条件及 v2 Base64url 编解码，补充双向互操作测试和性能基准。
- 使用 `moon add wccerty/macaroon@0.4.0` 安装历史版本。
