# 依赖与参考来源

本项目源代码使用 [Apache-2.0](LICENSE)。运行 `moon tree` 可核对 [moon.mod](moon.mod) 中的模块依赖。本库和测试均只导入工具链自带的标准库及本模块内的包，无外部 Mooncakes 依赖，也不链接下表中的 C、Python 实现。

| 名称与许可 | 使用范围 | 在仓库中核对 |
| --- | --- | --- |
| [moonbitlang/core](https://github.com/moonbitlang/core) · [Apache-2.0](https://github.com/moonbitlang/core/blob/main/LICENSE) | 随工具链提供的缓冲区、编码、JSON、宿主随机源及内建类型 | [codec](codec/moon.pkg)、[crypto](crypto/moon.pkg)、[token](token/moon.pkg) |
| [libmacaroons](https://github.com/rescrv/libmacaroons/tree/ca0211d8633c270b73e803cf7c2269f3b81cf530) · [BSD-3-Clause](https://github.com/rescrv/libmacaroons/blob/ca0211d8633c270b73e803cf7c2269f3b81cf530/LICENSE) | 参考协议文档、README 银行示例、`test/issue_48` 与 `test/unit`，保留参考数据及原判定。MoonBit 实现独立编写 | [参考向量](codec/reference_test.mbt)、[银行示例](token/token_test.mbt)、[验证](verifier/verify_test.mbt)、[迁移样本](cookbook/format_migration/main.mbt) |
| [pymacaroons 0.13.0](https://pypi.org/project/pymacaroons/0.13.0/#license) · MIT | 生成的跨语言测试数据，包括稀疏 JSON 和绑定凭证 | [互操作测试](codec/pymacaroons_test.mbt) |
| [libsodium](https://github.com/jedisct1/libsodium) · [ISC](https://github.com/jedisct1/libsodium/blob/master/LICENSE) | 生成的 secretbox 输出和连续 512 轮的参考摘要。原始记录未注明生成器版本 | [封装测试](crypto/secretbox_test.mbt) |
| [actions/checkout](https://github.com/actions/checkout/blob/3d3c42e5aac5ba805825da76410c181273ba90b1/LICENSE) · MIT | 仅供 GitHub Actions 检出源码，不随包分发 | 仓库中的 `.github/workflows/ci.yml` |

**随包保留的声明**　libmacaroons 参考数据的完整版权、许可条件和免责声明见[参考数据许可](docs/wire-formats.md#参考数据许可)。再分发这些数据时请一并保留该声明。pymacaroons 和 libsodium 仅用于生成测试输出，未引入其实现源码。

**标准资料**　[SHA-256 常量](crypto/sign.mbt)依据 [FIPS 180-4 §4.2.2](https://doi.org/10.6028/NIST.FIPS.180-4)。[HMAC-SHA256 测试](crypto/sign_test.mbt)使用 [RFC 4231](https://www.rfc-editor.org/rfc/rfc4231) 第 1 和第 6 组测试向量。
