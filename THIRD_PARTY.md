# 依赖与参考来源

本项目源代码使用 [Apache-2.0](LICENSE)。运行 `moon tree` 可核对 [moon.mod](moon.mod) 中的模块依赖。本库、MoonBit 测试与性能基准只导入工具链自带的标准库及本模块内的包，无外部 Mooncakes 依赖。源码仓库另有独立 Python 互操作测试。

| 名称与许可 | 使用范围 | 在仓库中核对 |
| --- | --- | --- |
| [moonbitlang/core](https://github.com/moonbitlang/core) · [Apache-2.0](https://github.com/moonbitlang/core/blob/main/LICENSE) | 随工具链提供的缓冲区、编码、JSON、宿主随机源及内建类型 | [codec](codec/moon.pkg)、[crypto](crypto/moon.pkg)、[token](token/moon.pkg) |
| [libmacaroons](https://github.com/rescrv/libmacaroons/tree/ca0211d8633c270b73e803cf7c2269f3b81cf530) · [BSD-3-Clause](https://github.com/rescrv/libmacaroons/blob/ca0211d8633c270b73e803cf7c2269f3b81cf530/LICENSE) | 参考协议文档、README 银行示例、`test/issue_48` 与 `test/unit`，保留参考数据及原判定。MoonBit 实现独立编写 | [参考向量](codec/reference_test.mbt)、[银行示例](token/token_test.mbt)、[验证](verifier/verify_test.mbt)、[迁移样本](cookbook/format_migration/main.mbt) |
| [pymacaroons 0.13.0](https://pypi.org/project/pymacaroons/0.13.0/#license) · MIT | 离线跨语言数据，以及仓库中双向签发和验证的参考实现 | [固定向量](codec/pymacaroons_test.mbt)、[运行说明](README.md#双向互操作测试) |
| [libsodium](https://github.com/jedisct1/libsodium) · [ISC](https://github.com/jedisct1/libsodium/blob/master/LICENSE) | 生成的 secretbox 输出和连续 512 轮的参考摘要。原始记录未注明生成器版本 | [封装测试](crypto/secretbox_test.mbt) |
| [actions/checkout](https://github.com/actions/checkout/blob/3d3c42e5aac5ba805825da76410c181273ba90b1/LICENSE) · MIT | 仅供 GitHub Actions 检出源码，不随包分发 | 仓库中的 `.github/workflows/ci.yml` |

**互操作测试环境**　源码树的 `interop/requirements.txt` 固定 pymacaroons 和支持包 [PyNaCl 1.6.2](https://pypi.org/project/PyNaCl/1.6.2/)（Apache-2.0）、[six 1.17.0](https://pypi.org/project/six/1.17.0/)（MIT）、[cffi 2.1.1](https://pypi.org/project/cffi/2.1.1/)（MIT-0）、[pycparser 3.12](https://pypi.org/project/pycparser/3.12/)（BSD-3-Clause）。这些包只在独立 Python 环境安装。测试桥与脚本通过 `interop/.moonignore` 排除，均不随 Mooncakes 包分发。

**随包保留的声明**　libmacaroons 参考数据的完整版权、许可条件和免责声明见[参考数据许可](docs/wire-formats.md#参考数据许可)。再分发这些数据时请一并保留该声明。本库不包含 pymacaroons 或 libsodium 的实现源码。

**标准资料**　[SHA-256 常量](crypto/sign.mbt)依据 [FIPS 180-4 §4.2.2](https://doi.org/10.6028/NIST.FIPS.180-4)。[HMAC-SHA256 测试](crypto/sign_test.mbt)使用 [RFC 4231](https://www.rfc-editor.org/rfc/rfc4231) 第 1 和第 6 组测试向量。
