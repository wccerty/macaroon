# Macaroon 验收自查报告

**2026-12-22 · wccerty/macaroon · 0.3.0 正式版**

**结论**　[发布提交 eb1c3e9](https://github.com/wccerty/macaroon/commit/eb1c3e9c7617a142e8c7882a15f9b0238be57116) 的 [GitHub Actions #8](https://github.com/wccerty/macaroon/actions/runs/50986311478) 全部通过后，已在 [Mooncakes](https://mooncakes.io/docs/wccerty/macaroon) 正式发布 `0.3.0`。四个后端各运行调试和优化测试，每组 93/93 通过。独立模块从注册表下载后，3 项接入测试全部通过，44 个文件与发布提交逐字节一致。

主赛 GitLink 镜像尚未核实。本文记录工程自查结果，最终验收由赛事方判定。上版记录见 [0.2.0 验收报告](https://github.com/wccerty/macaroon/blob/0fca414f107b7e1c6de71e9dce22cc4eeced6d54/.github/ACCEPTANCE.md)。

## 1. 核查口径和版本

- [OSC2026 主赛官网](https://moonbitlang.github.io/OSC2026/)及其[公开验收条款源码](https://github.com/moonbitlang/OSC2026/blob/main/main/main.mbt#L1031-L1056)列出语言、公开仓库、README、示例、CI、测试、Mooncakes 与开源要求。[仓库检查说明](https://github.com/moonbitlang/OSC2026/blob/main/main/main.mbt#L1756-L1769)也涉及提交记录。
- [主赛飞书章程](https://bxup9uklfcb.feishu.cn/wiki/Cv5owfd9xiT9Z5k6d8scJlV0n1a)和[十二月赛飞书章程](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd)正文未能直接读取。下表按[主赛章程公开转录的阶段三](https://github.com/Milky2018/osc2026-guide/blob/main/references/2026%20MoonBit%20国产基础软件开源大赛章程.md)九项顺序组织。双平台要求来自转录，须以赛事方原文确认。
- 工作区申报材料标明**十二月黑客松**，对应[十二月赛官网](https://moonbitlang.github.io/Hackathon2026/)的六项标准，另列于第 3 节。两场活动的资格、期限和提交渠道分别确认。本次只核查工程和可查的交付记录。

| 对象 | 核查结果 |
| --- | --- |
| [申报时的提交](https://github.com/wccerty/macaroon/commit/608375e91f5a13a4adc9b1497b271d9bc2a563f1) | 申报材料记录的 55 项测试和当时未发布状态仅适用于该历史时点。 |
| [公开仓库](https://github.com/wccerty/macaroon) | GitHub 元数据为 public。发布提交为 `eb1c3e9c7617a142e8c7882a15f9b0238be57116`。可查看 [0.2.0 至 0.3.0 的变更](https://github.com/wccerty/macaroon/compare/82653eb...eb1c3e9)。 |
| [发布源码](https://github.com/wccerty/macaroon/tree/eb1c3e9c7617a142e8c7882a15f9b0238be57116) | 从固定 Git 提交导出独立目录，核对打包清单，等待 CI 通过后发布。首个提交日期为 2026-12-19，至本次发布共 32 个提交。 |
| Mooncakes | 2026-12-22 14:03:01（北京时间）发布。预检返回 `202 Accepted`，正式发布返回 `200 OK`。`moon view wccerty/macaroon --versions` 列出 `0.3.0`、`0.2.0` 和 `0.1.0`。 |

## 2. OSC2026 逐项核对

| # | 验收项目 | 自查结果与证据 |
| --- | --- | --- |
| 1 | 主要实现语言 | **通过**。四个库包、三个示例和测试均使用 MoonBit。工作流使用 Bash 调用工具链。 |
| 2 | 公开仓库、可追踪提交 | **部分核实**。GitHub 可访问，发布提交及其历史已公开。Git 只配置 GitHub 远端，未查到本项目 GitLink 镜像证据。 |
| 3 | 工程结构与核心能力 | **通过**。[crypto](../crypto/) 提供底层运算，[token](../token/) 构造不可变令牌，[codec](../codec/) 和 [verifier](../verifier/) 分别负责线格式与授权。条件委托、凭证绑定、嵌套验证和格式迁移有可执行对照。 |
| 4 | README 可复现 | **通过**。[README](../README.md) 包含安装、导入、最小测试、预期输出、限制与复现命令。独立模块从注册表安装正式版后，零警告检查和三项接入测试通过。 |
| 5 | 持续集成 | **通过**。[工作流](workflows/ci.yml) 在 Ubuntu 上运行。[发布提交的 15 个步骤](https://github.com/wccerty/macaroon/actions/runs/50986311478/job/157406023004)均成功，包括格式、全后端静态检查、接口、文档、构建、调试和优化测试、示例输出与打包复测。 |
| 6 | 可运行示例 | **3/3 通过**。逐行核对[只读报表](../cookbook/readonly_attenuation/main.mbt)、[二次认证](../cookbook/third_party_auth/main.mbt)和[历史格式迁移](../cookbook/format_migration/main.mbt)的全部 9 行输出，含错资源、错绑、错会话与数据改动的拒绝结果。 |
| 7 | 核心路径测试 | **通过**。18 个测试文件，另有 4 个可执行文档示例。每组 93 项。测试数据、范围和未覆盖情况见第 4 节。 |
| 8 | Mooncakes 发布 | **通过**。模块名、版本、仓库、README、SPDX 许可与描述已核对。已下载正式包并比对文件，复验方法见第 5 节。 |
| 9 | 开源许可及第三方来源 | **仓库材料已核对**。[LICENSE](../LICENSE) 与 [moon.mod](../moon.mod) 均为 [OSI 认可的 Apache-2.0](https://opensource.org/license/apache-2.0)。[第三方声明](../THIRD_PARTY.md) 区分标准库、协议样本、生成数据和 CI 工具。[BSD 声明](../docs/wire-formats.md#参考数据许可)与上游固定提交逐字核对，忽略排版空白后一致。维护者仍须确认全部贡献的来源与授权。 |

## 3. 十二月赛补充核对

| 官网项目 | 本项目证据或待办 |
| --- | --- |
| MoonBit 为主 | 见第 2 节第 1 项。 |
| 仓库公开 | GitHub 已核实。[开发历史](https://github.com/wccerty/macaroon/commits/eb1c3e9c7617a142e8c7882a15f9b0238be57116)与发布提交可公开追踪。 |
| 能够运行 | 三个场景可以从仓库直接运行，独立模块可按 README 接入。 |
| 工作有效 | 申报材料按新建项目描述。[申报至发布的 13 个提交](https://github.com/wccerty/macaroon/compare/608375e...eb1c3e9)涉及跨语言向量、不可变性、位置核对、Unicode、v1 兼容、整组凭证解码和工程验证。最终有效贡献由赛事方核定。 |
| 开源合规 | 见第 2 节第 9 项。仓库说明为独立协议实现，附原项目、许可与参考范围。 |
| AI 可解释 | README 已说明 Codex 的辅助范围。作者应能解释权限为何只能收窄、位置为何需要额外核对、凭证为何绑定最终根签名，以及为何绑定不能防止整套凭证重放。个人掌握情况、报名和初审状态不能从源码判定。 |

## 4. 本轮改动与验证数据

**兼容性**　对照 `0.2.0` 和 `0.3.0` 四个库包的 `pkg.generated.mbti`，仅新增 [`@codec.decode_request` 和 `@codec.RequestError`](../codec/request.mbt)。现有接口签名保持不变，未增加外部模块依赖。

**整组凭证解码**　服务端可以在解析前检查凭证数量、单条记录大小以及根令牌与所有凭证的总字节数。解析失败时可区分根令牌与第几份凭证出错，并取得原始格式错误。调用方仍需限制传输层请求体大小，解码成功后仍须验签。[保险库示例](../cookbook/third_party_auth/main.mbt) 使用二进制根令牌和 JSON 凭证，原有四种授权结果保持不变。

**新增验证**　[专项测试](../codec/request_test.mbt) 6/6 通过，覆盖负值和零值、恰好达标与超限、累计超过 32 位整数上限、错误索引、混合格式与稀疏 JSON。另增 1 个可执行文档示例，测试总数从 86 项增至 93 项。

验证环境为 Windows，`moon 0.1.20261207 (454d7df)`、`moonc v1.0.0-rc2+ca74ebe6d`、Node.js `v24.19.0`。以下为本轮实测结果。

| 后端 | 调试通过 / 总数 | 优化通过 / 总数 |
| --- | ---: | ---: |
| Wasm | 93 / 93 | 93 / 93 |
| Wasm GC | 93 / 93 | 93 / 93 |
| JavaScript | 93 / 93 | 93 / 93 |
| Native | 93 / 93 | 93 / 93 |

- `moon fmt --check`、`moon check`、`moon check --target all --deny-warn`、`moon info --target all`、`moon doc`、`moon build` 和 `git diff --check` 均通过。
- [libmacaroons 对照](../codec/reference_test.mbt) 19/19，含 6 条授权、10 条拒绝及 3 组各 9 条转换路径。[pymacaroons 对照](../codec/pymacaroons_test.mbt) 3/3，含嵌套凭证的 27 种格式组合。这些在 93 项内计数。
- `moon coverage analyze -- -f full_summary` 报告 575/652 个覆盖点（88.2%）。去掉单独用 `moon run` 检查的示例入口后，库代码为 575/578（99.5%），其中新增的 `codec/request.mbt` 为 28/28。未满覆盖的文件为 `codec/json.mbt`、`codec/wire.mbt`、`token/token.mbt`。覆盖点比例不代表分支覆盖率或密码安全证明。
- 按 [MoonBit 模块规范](https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html) 核对包名、语义版本、README、许可证和打包清单。`moon tree` 无外部模块依赖。压缩包内 44 个文件与工作树内容一致，含源码、示例、测试、许可和文档，无构建缓存和本地依赖目录。解压后 `moon check --deny-warn` 与 `moon test` 通过，93/93。

## 5. 正式包与源码复验

在独立 MoonBit 模块中运行以下命令，按 [README](../README.md#安装与接入) 添加测试导入和示例。

```sh
moon view wccerty/macaroon@0.3.0
moon add wccerty/macaroon@0.3.0
moon tree
moon check --deny-warn
moon test
```

本次复验使用新建的独立模块，`moon tree` 显示 `wccerty/macaroon@0.3.0`，零警告检查通过。共运行以下三项下游测试，均通过。它们单独计数，不计入上表的 93 项。

| 场景 | 验证结果 |
| --- | --- |
| [README 最小测试](../README.md#安装与接入) | 第 7 号报表的只读凭证通过验签与条件核对。 |
| [API 指南的整组解码](../docs/api.md#整组凭证解码) | v2 二进制根令牌和 JSON 凭证解码后，资源、绑定和会话条件均通过。 |
| 解析前拒绝超限输入 | 根令牌为 `b"?"`、凭证为 `b"??"`，数量上限 1，总预算 2 字节。返回 `RequestTooLarge(2)`，未进入格式解析。 |

逐字节比对下载目录、上传归档和 Git 发布提交，44/44 一致。Git 中的 `.gitignore`、工作流配置及验收报告未进入发布包。

源码复验需要 Node.js 和本机 C 编译环境。在新的目录中检出固定发布提交。已发布版本无需重复执行发布预检，同版本再次提交会产生版本冲突。

```sh
git clone https://github.com/wccerty/macaroon.git
cd macaroon
git checkout --detach eb1c3e9c7617a142e8c7882a15f9b0238be57116
moon version --all
moon fmt --check
moon check --target all --deny-warn
moon info --target all
moon doc
moon build
moon test
moon test codec/request_test.mbt -v
moon test --target all
moon test --target all --release
moon coverage analyze -- -f full_summary
moon run cookbook/readonly_attenuation
moon run cookbook/third_party_auth
moon run cookbook/format_migration
moon tree
moon package --list
moon view wccerty/macaroon --versions
```

## 6. 仍需确认的事项

1. 确认最终参赛场次与当期通知。如按主赛双平台要求交付，补可公开访问的 GitLink 仓库及对应提交证据。
2. 密码实现未经过独立安全审计。业务部署前另行评估密钥管理、随机源、请求总量限制、时钟和防重放策略。
