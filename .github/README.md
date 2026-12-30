# Macaroon · MoonBit 可委托授权令牌库

[![CI](https://github.com/wccerty/macaroon/actions/workflows/ci.yml/badge.svg)](https://github.com/wccerty/macaroon/actions/workflows/ci.yml)

用 MoonBit 签发可逐步收窄权限的凭证，验证第三方授权，并在 v1、v2 二进制和 v2 JSON 之间迁移。库只依赖 MoonBit 核心库。

**[运行报表分享演示](../applications/report_access/README.md#快速复现)** · [授权 CLI](../applications/report_access/README.md#离线验证-cli) · [库接入教程](../README.md#安装与接入) · [API 与错误处理](../docs/api.md) · [Mooncakes](https://mooncakes.io/docs/wccerty/macaroon)

## [在线打开授权实验室 ↗](https://wccerty.github.io/macaroon/)

浏览器中直接运行 MoonBit 编译的 WebAssembly。先验证一次 40 行的请求，再收窄为销售只读，改用 POST 重试。观察拒绝时的余额、撤销和到期行为。演示只使用本地临时密钥。

[实验步骤与本地运行](../playground/README.md) · [通用授权状态管理](../state/README.md) · [多租户委托 CLI](../state/README.md#原生命令行) · [CLI 格式转换和批量验证](../applications/report_access/README.md#管道与批量验证)

## 试用限时报表分享

财务人员允许同事查看一份报表两次。同事读取一次后，管理员撤销剩余权限。下列命令会启动本机 HTTP 服务，依次执行签发、读取、查询余量、撤销和再次读取，最后自动关闭服务。

从仓库根目录运行。需要 MoonBit（moonc ≥ 1.0.0-rc3）、原生 C 编译环境、Python 3.11 和 Node.js 20 或更新版本。首次解析依赖需要网络。

```sh
cd applications/report_access
moon update
moon tree
python build.py
python demo.py
```

报表 7 的两张发票合计 **17,300 分**。首次读取后剩余 **1 次**，撤销后再次读取返回 **HTTP 403**。可替换[样例发票](../applications/report_access/sales.json)，或按[服务端指南](../applications/report_access/README.md)接入自己的客户端。

应用从 Mooncakes 安装 0.4.0。CLI 可以离线签发、收窄和验证凭证。撤销和剩余次数由[服务端](../applications/report_access/access/service.mbt)在线检查，所有副本共用配额。示例仅监听本机，进程重启后授权记录清空。

## 在项目中使用库

在自己的 MoonBit 模块根目录执行以下命令。仅使用库无需构建演示应用。

```sh
moon add wccerty/macaroon@0.5.0
```

[完整 README](../README.md) 提供可复制的导入和测试代码。也可以在本仓库根目录直接运行以下示例。

| 场景 | 命令 |
| --- | --- |
| 多租户批量导出与整批额度 | `moon run delegation/example` |
| 限时授权及到期拒绝 | `moon run cookbook/timed_share` |
| 只读委托与跨报表拒绝 | `moon run cookbook/readonly_attenuation` |
| 第三方二次认证与凭证绑定 | `moon run cookbook/third_party_auth` |
| 历史格式迁移 | `moon run cookbook/format_migration` |

## 多租户批量授权与额度管理

0.5.0 提供 [delegation](../delegation/README.md) 和 [state](../state/README.md#接入示例)。在仓库根目录运行 `moon run delegation/example`，可看到 100 行导出获准，101 行、跨目录、跨租户和过期请求均被拒绝。服务端还可以跨请求共享额度、撤销副本并回收过期记录。

## 版本与功能演进

从 [0.1.0 的签发、委托、绑定和格式迁移](https://github.com/wccerty/macaroon/tree/608375e91f5a13a4adc9b1497b271d9bc2a563f1) 起，后续版本保留了原有公开接口。

| 交付范围 | 主要变化 | 复现与验证 |
| --- | --- | --- |
| [0.2.0](https://github.com/wccerty/macaroon/compare/608375e...82653eb) | 增加验证预算、可信位置核对和 v1 兼容选项，改进外部格式解析 | [验证限制](../verifier/limits_test.mbt) · [线格式](../docs/wire-formats.md) |
| [0.3.0](https://github.com/wccerty/macaroon/compare/82653eb...eb1c3e9) | 解码前限制根令牌及第三方凭证的总字节数和数量，定位出错记录 | [整组凭证测试](../codec/request_test.mbt) |
| [0.4.0](https://github.com/wccerty/macaroon/compare/eb1c3e9...704c6e3) | 增加受众、方法、路径和时间策略，支持批量追加条件、v2 Base64url 和 Python 双向互验 | [策略测试](../policy/policy_test.mbt) · [性能基准](../docs/benchmarks.md) · [互操作](../README.md#双向互操作测试) |
| [0.5.0](../CHANGELOG.md) | 增加多租户委托、跨请求额度、撤销与整组凭证消费 | [范围测试](../delegation/delegation_test.mbt) · [额度测试](../state/store_test.mbt) · [传输测试](../state/wire_test.mbt) |
| [仓库应用](../applications/report_access/) | 原生授权 CLI、报表汇总、限次分享和撤销。独立构建并保留对 0.4.0 的兼容性验证 | [HTTP 集成测试](../applications/report_access/integration.py) · [容量与金额边界](../applications/report_access/access/limits_test.mbt) |

## 开发与许可

[开发与复现](../README.md#开发与复现) · [Apache-2.0](../LICENSE) · [第三方来源](../THIRD_PARTY.md)

开发中使用 Codex 辅助实现、兼容性排查、测试与文档。密码实现未经独立安全审计。部署前请评估密钥管理、可信时钟、重放风险及授权存储。
